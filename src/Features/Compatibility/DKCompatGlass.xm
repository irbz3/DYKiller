// DKCompatGlass.xm — iOS 18–25 fallback for DYKiller's top and bottom liquid-glass controls.
// Deliberately hooks only the two Douyin containers; it does not swizzle UIView globally.
#import "DKCompatGlassView.h"
#import "DKGlassGuard.h"
#import "DKKeys.h"
#import "DKAdjustRange.h"
#import <objc/runtime.h>

static char kDKCompatTopCenterKey;
static char kDKCompatTopLeftKey;
static char kDKCompatTopRightKey;
static char kDKCompatBottomKey;
static char kDKCompatPlusKey;
static char kDKCompatBottomMaskKey;
static char kDKCompatPlusAnchorKey;
static char kDKCompatIndividualSlotFrameKey;
static char kDKCompatTopRetryKey;
static char kDKCompatBottomRetryKey;
static char kDKCompatBottomPostLayoutKey;
static char kDKCompatGlassRemovalKey;
static char kDKCompatSelectionPillKey;
static char kDKCompatTopSelectionPillKey;
static char kDKCompatTopCenterPendingHideKey;
static char kDKCompatTopLeftPendingHideKey;
static char kDKCompatTopRightPendingHideKey;
static __weak UIView *gDKCompatBottomBar;

static UIUserInterfaceStyle DKCompatAdaptiveStyleForHost(UIView *host);
static id DKCompatObject(id object, NSString *key);

static UIView *DKCompatFindSelectedSegment(UIView *root) {
    if (!root || root.hidden || root.alpha <= 0.05 || root.layer.opacity <= 0.05) return nil;
    BOOL selected = [root isKindOfClass:UIControl.class] && ((UIControl *)root).selected;
    id status = DKCompatObject(root, @"status");
    if ([status respondsToSelector:@selector(integerValue)] && [status integerValue] == 2) selected = YES;
    if (selected && root.bounds.size.width > 8.0 && root.bounds.size.height > 8.0) return root;
    for (UIView *child in root.subviews) {
        UIView *match = DKCompatFindSelectedSegment(child);
        if (match) return match;
    }
    return nil;
}

static id DKCompatObject(id object, NSString *key) {
    if (!object || !key.length) return nil;
    @try { return [object valueForKey:key]; }
    @catch (__unused NSException *e) { return nil; }
}

static UIView *DKCompatValue(UIView *view, NSString *key) {
    id value = DKCompatObject(view, key);
    return [value isKindOfClass:UIView.class] ? value : nil;
}

static void DKCompatUpdateGeometry(DKCompatGlassView *glass, CGRect frame, CGFloat radius) {
    if (!glass || CGRectIsEmpty(frame)) return;
    // Geometry is applied synchronously with Core Animation actions disabled.
    // This prevents implicit mask/corner interpolation during pinch-zoom layouts.
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!CGRectEqualToRect(glass.frame, frame)) glass.frame = frame;
    if (fabs(glass.layer.cornerRadius - radius) > 0.25) glass.layer.cornerRadius = radius;
    [CATransaction commit];
}

static DKCompatGlassView *DKCompatGlass(UIView *host, const void *key, CGRect frame, CGFloat radius, BOOL clear) {
    if (!host || CGRectIsEmpty(frame)) return nil;
    DKCompatGlassView *glass = objc_getAssociatedObject(host, key);
    if (!glass) {
        glass = [[DKCompatGlassView alloc] initWithClear:clear];
        objc_setAssociatedObject(host, key, glass, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [host insertSubview:glass atIndex:0];
        [glass animateMaterialIn];
    } else if (objc_getAssociatedObject(glass, &kDKCompatGlassRemovalKey)) {
        // Reuse the same material if the control reappears during its exit
        // transition. This prevents two overlapping UIVisualEffectViews.
        objc_setAssociatedObject(glass, &kDKCompatGlassRemovalKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [glass animateMaterialIn];
    }
    glass.clear = clear;
    // Apply the same live light/dark inference to top-bar glass as the bottom bar.
    // Previously only DKCompatApplyBottomBar assigned adaptiveStyle, leaving every
    // top capsule in the app's default (often milky-light) material appearance.
    glass.adaptiveStyle = DKCompatAdaptiveStyleForHost(host);
    DKCompatUpdateGeometry(glass, frame, radius);
    glass.layer.masksToBounds = YES;
    return glass;
}


static BOOL DKCompatIsDescendantOfHost(UIView *view, UIView *host) {
    if (!view || !host) return NO;
    for (UIView *current = view; current; current = current.superview) {
        if (current == host) return YES;
    }
    return NO;
}

static BOOL DKCompatIsVisibleInHost(UIView *view, UIView *host) {
    if (!view || !host) return NO;
    for (UIView *current = view; current; current = current.superview) {
        if (current.hidden || current.alpha <= 0.01 || current.layer.opacity <= 0.01) return NO;
        if (current == host) return YES;
    }
    return NO;
}

// Treat an item as visible only while at least one of its actual text/image
// descendants is visible. This keeps orphan glass pills from surviving hidden items.
static BOOL DKCompatHasVisibleVisualContent(UIView *view, UIView *host) {
    if (!DKCompatIsVisibleInHost(view, host)) return NO;
    if ([view isKindOfClass:UILabel.class]) return ((UILabel *)view).text.length > 0;
    if ([view isKindOfClass:UIImageView.class]) return ((UIImageView *)view).image != nil;
    for (UIView *child in view.subviews) {
        if (DKCompatHasVisibleVisualContent(child, host)) return YES;
    }
    return view.subviews.count == 0;
}

static void DKCompatRemoveGlass(UIView *host, const void *key) {
    if (!host) return;
    DKCompatGlassView *glass = objc_getAssociatedObject(host, key);
    if (!glass || objc_getAssociatedObject(glass, &kDKCompatGlassRemovalKey)) return;
    // Hide the material immediately; the view is removed without a fade.
    objc_setAssociatedObject(glass, &kDKCompatGlassRemovalKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [glass animateMaterialOutWithCompletion:^{
        if (objc_getAssociatedObject(host, key) != glass ||
            !objc_getAssociatedObject(glass, &kDKCompatGlassRemovalKey)) return;
        objc_setAssociatedObject(host, key, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(glass, &kDKCompatGlassRemovalKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [glass removeFromSuperview];
    }];
}

static void DKCompatSetBottomShapeMask(DKCompatGlassView *glass,
                                           CGRect surfaceFrame,
                                           CGRect capsuleFrame,
                                           CGRect disc,
                                           BOOL includeDisc) {
    if (!glass) return;
    CAShapeLayer *mask = objc_getAssociatedObject(glass, &kDKCompatBottomMaskKey);
    if (!mask) {
        mask = [CAShapeLayer layer];
        objc_setAssociatedObject(glass, &kDKCompatBottomMaskKey, mask, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    // Build one connected silhouette from overlapping capsule + publish disc
    // paths. Both are parts of the SAME mask and SAME UIVisualEffectView; overlap
    // removes the seam while preserving the intended raised publish-button contour.
    CGRect capsule = CGRectOffset(capsuleFrame,
                                  -CGRectGetMinX(surfaceFrame),
                                  -CGRectGetMinY(surfaceFrame));
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:capsule
                                                    cornerRadius:CGRectGetHeight(capsule) / 2.0];
    if (includeDisc && !CGRectIsEmpty(disc)) {
        CGRect circle = CGRectOffset(disc,
                                     -CGRectGetMinX(surfaceFrame),
                                     -CGRectGetMinY(surfaceFrame));
        [path appendPath:[UIBezierPath bezierPathWithOvalInRect:circle]];
    }
    // Avoid implicit Core Animation interpolation while Douyin is resizing the
    // bar (including two-finger media zoom). The mask is updated only when changed.
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!CGRectEqualToRect(mask.frame, glass.bounds)) mask.frame = glass.bounds;
    mask.fillRule = kCAFillRuleNonZero;
    mask.fillColor = UIColor.blackColor.CGColor;
    if (!mask.path || !CGPathEqualToPath(mask.path, path.CGPath)) {
        mask.path = path.CGPath;
    }
    if (glass.layer.mask != mask) glass.layer.mask = mask;
    [CATransaction commit];
}

static CGRect DKCompatFrameInContainer(UIView *view, UIView *container) {
    if (!view || !container || view.window != container.window) return CGRectZero;
    return [view convertRect:view.bounds toView:container];
}

// Douyin changes tab-title ink polarity with the video/page background. Use that live
// foreground color as a practical contrast signal on iOS 18, where UIKit has no public
// API for reading the pixels behind a UIVisualEffectView.
static void DKCompatCollectLabelInk(UIView *view, NSUInteger *lightCount, NSUInteger *darkCount) {
    if (!view || view.hidden || view.alpha < 0.15 || view.layer.opacity < 0.15) return;
    UIColor *ink = nil;
    if ([view isKindOfClass:UILabel.class] && ((UILabel *)view).text.length > 0) {
        UILabel *label = (UILabel *)view;
        ink = [label.textColor resolvedColorWithTraitCollection:label.traitCollection];
    } else if ([view isKindOfClass:UIImageView.class]) {
        UIImageView *imageView = (UIImageView *)view;
        // Count template icons as well as text. The top bar is often icon-only,
        // so label-only inference silently fell back to the pale system material.
        if (imageView.image && imageView.image.renderingMode == UIImageRenderingModeAlwaysTemplate) {
            ink = [imageView.tintColor resolvedColorWithTraitCollection:imageView.traitCollection];
        }
    }
    if (ink) {
        CGFloat r = 0.0, g = 0.0, b = 0.0, a = 0.0, white = 0.0;
        BOOL valid = [ink getRed:&r green:&g blue:&b alpha:&a];
        if (!valid && [ink getWhite:&white alpha:&a]) r = g = b = white, valid = YES;
        if (valid && a >= 0.45) {
            CGFloat luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b;
            if (luminance >= 0.55) (*lightCount)++;
            else (*darkCount)++;
        }
    }
    for (UIView *child in view.subviews) DKCompatCollectLabelInk(child, lightCount, darkCount);
}

static UIUserInterfaceStyle DKCompatAdaptiveStyleForHost(UIView *host) {
    if (!host) return UIUserInterfaceStyleUnspecified;
    NSUInteger lightInk = 0, darkInk = 0;
    DKCompatCollectLabelInk(host, &lightInk, &darkInk);
    if (lightInk == 0 && darkInk == 0) return UIUserInterfaceStyleUnspecified;
    return lightInk > darkInk ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
}

static UIUserInterfaceStyle DKCompatAdaptiveStyleForTabButtons(NSArray *buttons, UIView *bar) {
    NSUInteger lightInk = 0, darkInk = 0;
    for (id candidate in buttons) {
        if (![candidate isKindOfClass:UIView.class]) continue;
        UIView *button = candidate;
        NSInteger type = [DKCompatObject(candidate, @"type") respondsToSelector:@selector(integerValue)]
            ? [DKCompatObject(candidate, @"type") integerValue] : -1;
        if (type == 2 || !DKCompatHasVisibleVisualContent(button, bar)) continue;
        DKCompatCollectLabelInk(button, &lightInk, &darkInk);
    }
    if (lightInk == 0 && darkInk == 0) return UIUserInterfaceStyleUnspecified;
    // Light labels imply a dark underlying page; dark labels imply a light page.
    return lightInk > darkInk ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
}

static void DKCompatCancelPendingTopHide(UIView *host, const void *pendingKey) {
    if (host && pendingKey) objc_setAssociatedObject(host, pendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void DKCompatScheduleTopHide(UIView *host, UIView *target, const void *glassKey, const void *pendingKey) {
    if (!host || !target || !pendingKey || !DKCompatIsDescendantOfHost(target, host)) return;
    if (objc_getAssociatedObject(host, pendingKey)) return;
    NSObject *token = [NSObject new];
    objc_setAssociatedObject(host, pendingKey, token, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakHost = host;
    __weak UIView *weakTarget = target;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.42 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *strongHost = weakHost;
        UIView *strongTarget = weakTarget;
        if (!strongHost || objc_getAssociatedObject(strongHost, pendingKey) != token) return;
        objc_setAssociatedObject(strongHost, pendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        // A short alpha/hidden transition while swiping between videos is not a
        // real removal. Only detach glass after the same target remains hidden.
        if (strongTarget && DKCompatIsDescendantOfHost(strongTarget, strongHost) &&
            !DKCompatHasVisibleVisualContent(strongTarget, strongHost)) {
            DKCompatRemoveGlass(strongHost, glassKey);
        }
    });
}

static void DKCompatApplyTopBar(UIView *container) {
    if (@available(iOS 26.0, *)) return;
    BOOL enabled = [[NSUserDefaults standardUserDefaults] boolForKey:DKKeyTopBarGlass];
    if (!enabled) {
        DKCompatRemoveGlass(container, &kDKCompatTopCenterKey);
        DKCompatRemoveGlass(container, &kDKCompatTopLeftKey);
        DKCompatRemoveGlass(container, &kDKCompatTopRightKey);
        return;
    }

    UIView *control = DKCompatValue(container, @"segmentControlView");
    UIView *scroll = DKCompatValue(control, @"multiTabSegmentedControlScollWrapperView");
    UIView *left = DKCompatValue(container, @"leftContentView");
    UIView *right = DKCompatValue(container, @"discoverEntranceContentView");
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSInteger sideBarMode = [defaults integerForKey:DKKeyTopBarSideBarMode]; // 0 shown, 1 hidden, 2 removed
    NSInteger searchMode = [defaults integerForKey:DKKeyTopBarSearchMode];   // 0 shown, 1 hidden, 2 removed
    BOOL clear = [defaults boolForKey:DKKeyTopBarGlassClear];
    CGFloat scale = MAX(0.55, MIN(1.35, DKAdjustValue(DKKeyTopBarGlassHeight) / 100.0));
    CGFloat diameter = 36.0 * scale;

    if (control && scroll && DKCompatIsDescendantOfHost(scroll, container)) {
        if (DKCompatHasVisibleVisualContent(scroll, container)) {
            DKCompatCancelPendingTopHide(container, &kDKCompatTopCenterPendingHideKey);
            CGRect strip = DKCompatFrameInContainer(scroll, container);
            if (!CGRectIsEmpty(strip)) {
                CGFloat h = MIN(diameter, MAX(24.0, CGRectGetHeight(strip)));
                CGRect frame = CGRectMake(CGRectGetMinX(strip) - 5.0, CGRectGetMidY(strip) - h / 2.0,
                                          CGRectGetWidth(strip) + 10.0, h);
                CGFloat length = MAX(0.70, MIN(1.35, DKAdjustValue(DKKeyTopBarGlassLength) / 100.0));
                frame.size.width *= length;
                frame.origin.x = CGRectGetMidX(strip) - frame.size.width / 2.0;
                DKCompatGlassView *glass = DKCompatGlass(container, &kDKCompatTopCenterKey, frame, h / 2.0, clear);
                // Mirror the bottom navigation indicator in the top segment strip.
                // The indicator follows the actual selected control's live frame.
                UIView *selectedSegment = DKCompatFindSelectedSegment(scroll);
                if (glass && selectedSegment) {
                    UIView *pill = objc_getAssociatedObject(glass, &kDKCompatTopSelectionPillKey);
                    if (!pill) {
                        pill = [[UIView alloc] initWithFrame:CGRectZero];
                        pill.userInteractionEnabled = NO;
                        pill.layer.cornerCurve = kCACornerCurveContinuous;
                        pill.layer.masksToBounds = YES;
                        pill.alpha = 0.0;
                        objc_setAssociatedObject(glass, &kDKCompatTopSelectionPillKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                        [glass addSubview:pill];
                    }
                    CGRect target = CGRectInset(DKCompatFrameInContainer(selectedSegment, glass), 2.0, 2.0);
                    if (!CGRectIsEmpty(target)) {
                        BOOL dark = glass.adaptiveStyle == UIUserInterfaceStyleDark;
                        pill.backgroundColor = [UIColor colorWithWhite:(dark ? 1.0 : 0.0)
                                                                  alpha:(dark ? 0.16 : 0.075)];
                        pill.layer.borderWidth = 0.45;
                        pill.layer.borderColor = [UIColor colorWithWhite:(dark ? 1.0 : 0.0)
                                                                     alpha:(dark ? 0.20 : 0.12)].CGColor;
                        CGFloat targetRadius = CGRectGetHeight(target) / 2.0;
                        // Static indicator: track the selected segment without animation.
                        pill.frame = target;
                        pill.layer.cornerRadius = targetRadius;
                        pill.alpha = 1.0;
                    }
                }
            }
        } else {
            DKCompatScheduleTopHide(container, scroll, &kDKCompatTopCenterKey, &kDKCompatTopCenterPendingHideKey);
        }
    } else {
        // The subtree is temporarily detached during a page transition.
        // Keep the last native material frame until the hierarchy returns.
    }

    if (sideBarMode != 0) {
        DKCompatRemoveGlass(container, &kDKCompatTopLeftKey);
    } else if (left && DKCompatIsDescendantOfHost(left, container)) {
        if (DKCompatHasVisibleVisualContent(left, container)) {
            DKCompatCancelPendingTopHide(container, &kDKCompatTopLeftPendingHideKey);
            CGRect f = DKCompatFrameInContainer(left, container);
            CGFloat d = MIN(diameter, MIN(CGRectGetWidth(f), CGRectGetHeight(f)));
            if (d > 0.0) {
                DKCompatGlass(container, &kDKCompatTopLeftKey,
                              CGRectMake(CGRectGetMidX(f)-d/2, CGRectGetMidY(f)-d/2, d, d), d/2, clear);
            } else {
                DKCompatRemoveGlass(container, &kDKCompatTopLeftKey);
            }
        } else {
            DKCompatScheduleTopHide(container, left, &kDKCompatTopLeftKey, &kDKCompatTopLeftPendingHideKey);
        }
    } else {
        // Preserve the last frame only while the control subtree is detached.
    }

    if (searchMode != 0) {
        DKCompatRemoveGlass(container, &kDKCompatTopRightKey);
    } else if (right && DKCompatIsDescendantOfHost(right, container)) {
        if (DKCompatHasVisibleVisualContent(right, container)) {
            DKCompatCancelPendingTopHide(container, &kDKCompatTopRightPendingHideKey);
            CGRect f = DKCompatFrameInContainer(right, container);
            CGFloat d = MIN(diameter, MIN(CGRectGetWidth(f), CGRectGetHeight(f)));
            if (d > 0.0) {
                DKCompatGlass(container, &kDKCompatTopRightKey,
                              CGRectMake(CGRectGetMidX(f)-d/2, CGRectGetMidY(f)-d/2, d, d), d/2, clear);
            } else {
                DKCompatRemoveGlass(container, &kDKCompatTopRightKey);
            }
        } else {
            DKCompatScheduleTopHide(container, right, &kDKCompatTopRightKey, &kDKCompatTopRightPendingHideKey);
        }
    } else {
        // Preserve the last frame only while the control subtree is detached.
    }
}

static void DKCompatApplyBottomBar(UIView *bar) {
    if (@available(iOS 26.0, *)) return;
    if (!bar) return;
    gDKCompatBottomBar = bar;
    BOOL enabled = [[NSUserDefaults standardUserDefaults] boolForKey:DKKeyGlassTabBar];
    DKCompatGlassView *glass = objc_getAssociatedObject(bar, &kDKCompatBottomKey);
    if (!enabled) {
        DKCompatRemoveGlass(bar, &kDKCompatBottomKey);
        DKCompatRemoveGlass(bar, &kDKCompatPlusKey);
        return;
    }
    // Purge the legacy independent plus-glass view from earlier builds. The plus
    // button now belongs to the same continuous surface as the capsule.
    DKCompatRemoveGlass(bar, &kDKCompatPlusKey);

    CGRect bounds = bar.bounds;
    // During page changes Douyin temporarily reports empty bounds/buttons. Keep the
    // existing material attached; removing and recreating UIVisualEffectView flashes.
    if (CGRectIsEmpty(bounds)) return;
    NSArray *buttons = DKCompatObject(bar, @"tabBarButtons");
    if (![buttons isKindOfClass:NSArray.class]) return;

    NSMutableArray<NSValue *> *slotFrames = [NSMutableArray array];
    // Cache each slot on the button object itself, never by array index.
    // Douyin/plugins may reorder or remove hidden tabs; index-based reuse can then
    // assign another tab's old coordinates and make the glass jump.
    UIView *publishButton = nil;
    for (NSUInteger buttonIndex = 0; buttonIndex < buttons.count; buttonIndex++) {
        id candidate = buttons[buttonIndex];
        if (![candidate isKindOfClass:UIView.class]) continue;
        UIView *button = candidate;
        NSInteger type = [DKCompatObject(candidate, @"type") respondsToSelector:@selector(integerValue)]
            ? [DKCompatObject(candidate, @"type") integerValue] : -1;
        if (type == 2) {
            // Keep the original publish-button frame even while its icon is hidden.
            // That frame is the permanent vertical anchor for the whole glass bar.
            publishButton = button;
            continue;
        }

        // Never mix current-layout frames with cached frames from a previous
        // Douyin tab arrangement. During a transition a button can briefly detach
        // or report an empty frame; in that case keep the last complete glass
        // geometry and wait for the next layout pass instead of shifting the bar.
        CGRect itemFrame = DKCompatFrameInContainer(button, bar);
        if (CGRectIsEmpty(itemFrame)) return;
        [slotFrames addObject:[NSValue valueWithCGRect:itemFrame]];
    }

    CGRect anchorFrame = CGRectZero;
    BOOL hasAnchor = NO;
    if (publishButton) {
        CGRect current = DKCompatFrameInContainer(publishButton, bar);
        if (!CGRectIsEmpty(current)) {
            anchorFrame = current;
            hasAnchor = YES;
        }
    }

    // Keep the publish-button lobe in the glass silhouette while its child icon/text is
    // temporarily hidden or faded by Douyin. Descendant-content visibility is not
    // a stable geometry signal and caused the outer edge to lose/rebuild the disc.
    BOOL plusVisible = publishButton && !publishButton.hidden && hasAnchor;
    UIUserInterfaceStyle adaptiveStyle = DKCompatAdaptiveStyleForTabButtons(buttons, bar);
    CGFloat hScale = MAX(0.60, MIN(2.0, DKAdjustValue(DKKeyGlassTabBarCapsuleHeight) / 100.0));
    CGFloat plusScale = MAX(0.60, MIN(1.25, DKAdjustValue(DKKeyGlassTabBarPlusSize) / 100.0));
    CGFloat maxHeight = MAX(30.0, CGRectGetHeight(bounds) - 8.0);
    CGFloat diameter = 48.0;
    if (hasAnchor) {
        CGFloat baseDiameter = MIN(CGRectGetWidth(anchorFrame), CGRectGetHeight(anchorFrame));
        diameter = MIN(MAX(30.0, baseDiameter * plusScale), maxHeight);
    }
    CGFloat h = MIN(MAX(30.0, diameter * hScale), maxHeight);

    CGRect disc = CGRectZero;
    if (plusVisible && hasAnchor) {
        disc = CGRectMake(CGRectGetMidX(anchorFrame) - diameter / 2.0,
                          CGRectGetMidY(anchorFrame) - diameter / 2.0,
                          diameter, diameter);
    }

    // Use every tab's original slot, not only currently visible icons. Hiding any
    // icon therefore never shifts or resizes the glass capsule around the remaining ones.
    if (slotFrames.count == 0 && !glass) return;
    CGFloat minX = CGFLOAT_MAX;
    CGFloat maxX = -CGFLOAT_MAX;
    for (NSValue *value in slotFrames) {
        CGRect f = value.CGRectValue;
        minX = MIN(minX, CGRectGetMinX(f));
        maxX = MAX(maxX, CGRectGetMaxX(f));
    }
    if (slotFrames.count == 0 && glass) {
        // Keep the last stable geometry during transient empty-layout frames.
        return;
    }

    CGFloat widthScale = MAX(0.70, MIN(2.0, DKAdjustValue(DKKeyGlassTabBarCapsuleLength) / 100.0));
    // The mask must never be narrower than the real outer tab-button span.
    // Previously the fixed bounds.width - 16 cap could cut off edge buttons
    // even though minX/maxX had already been measured from their actual frames.
    CGFloat slotSpan = MAX(0.0, maxX - minX);
    CGFloat rawWidth = slotSpan + 24.0; // 12pt preferred clearance beyond each outer button edge.
    CGFloat requestedWidth = MAX(slotSpan, rawWidth * widthScale);
    CGFloat w = MIN(CGRectGetWidth(bounds), MAX(52.0, requestedWidth));
    // Keep the measured button span inside the capsule while clamping only the
    // optional outer clearance to the available bar bounds.
    CGFloat centerX = (minX + maxX) * 0.5;
    centerX = MIN(MAX(centerX, w * 0.5), CGRectGetWidth(bounds) - w * 0.5);

    // The plus-button coordinate is the sole vertical reference, whether the plus
    // icon is shown or hidden. Never switch to a newly calculated fallback position.
    // No fallback coordinate is permitted: without a captured plus-visible
    // anchor, keep the last known geometry (or wait until the anchor is available).
    if (!hasAnchor) return;
    CGFloat centerY = CGRectGetMidY(anchorFrame);
    CGRect capsuleFrame = CGRectMake(centerX - w / 2.0, centerY - h / 2.0, w, h);
    CGRect surfaceFrame = capsuleFrame;
    if (plusVisible && !CGRectIsEmpty(disc)) surfaceFrame = CGRectUnion(capsuleFrame, disc);

    if (!glass) {
        glass = [[DKCompatGlassView alloc] initWithClear:
            [[NSUserDefaults standardUserDefaults] boolForKey:DKKeyGlassTabBarClear]];
        objc_setAssociatedObject(bar, &kDKCompatBottomKey, glass, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSUInteger index = 0;
        for (NSUInteger i = 0; i < bar.subviews.count; i++) {
            UIView *candidate = bar.subviews[i];
            NSString *name = NSStringFromClass(candidate.class);
            if ([name containsString:@"Background"] || [name containsString:@"Blur"] ||
                [name containsString:@"Backdrop"] || [name containsString:@"SkinContainer"]) index = i + 1;
        }
        [bar insertSubview:glass atIndex:MIN(index, bar.subviews.count)];
        [glass animateMaterialIn];
    }

    BOOL clear = [[NSUserDefaults standardUserDefaults] boolForKey:DKKeyGlassTabBarClear];
    glass.clear = clear;
    glass.adaptiveStyle = adaptiveStyle;
    if (glass.superview != bar) [bar insertSubview:glass atIndex:0];
    // Keep the single continuous glass surface below all tab-button content.
    for (UIView *button in buttons) {
        if ([button isKindOfClass:UIView.class] && button.superview == bar) {
            NSUInteger glassIndex = [bar.subviews indexOfObjectIdenticalTo:glass];
            NSUInteger buttonIndex = [bar.subviews indexOfObjectIdenticalTo:button];
            if (glassIndex > buttonIndex) [bar insertSubview:glass belowSubview:button];
        }
    }
    DKCompatUpdateGeometry(glass, surfaceFrame, h / 2.0);
    glass.layer.masksToBounds = YES;
    DKCompatSetBottomShapeMask(glass, surfaceFrame, capsuleFrame, disc, plusVisible);
    // One persistent static selected-tab capsule.
    UIView *pill = objc_getAssociatedObject(glass, &kDKCompatSelectionPillKey);
    if (!pill) {
        pill = [[UIView alloc] initWithFrame:CGRectZero];
        pill.userInteractionEnabled = NO;
        pill.layer.cornerCurve = kCACornerCurveContinuous;
        pill.layer.masksToBounds = YES;
        pill.alpha = 0.0;
        objc_setAssociatedObject(glass, &kDKCompatSelectionPillKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [glass addSubview:pill];
    }
    UIView *selectedButton = nil;
    for (id candidate in buttons) {
        if (![candidate isKindOfClass:UIView.class]) continue;
        id status = DKCompatObject(candidate, @"status");
        if ([status respondsToSelector:@selector(integerValue)] && [status integerValue] == 2 &&
            DKCompatIsVisibleInHost((UIView *)candidate, bar) &&
            DKCompatHasVisibleVisualContent((UIView *)candidate, bar)) {
            selectedButton = candidate;
            break;
        }
    }
    if (selectedButton) {
        CGRect target = CGRectInset(DKCompatFrameInContainer(selectedButton, glass), 3.0, 4.0);
        if (!CGRectIsEmpty(target)) {
            UIColor *fill = [UIColor colorWithWhite:(adaptiveStyle == UIUserInterfaceStyleDark ? 1.0 : 0.0)
                                                alpha:(adaptiveStyle == UIUserInterfaceStyleDark ? 0.16 : 0.075)];
            pill.backgroundColor = fill;
            pill.layer.borderWidth = 0.45;
            pill.layer.borderColor = [UIColor colorWithWhite:(adaptiveStyle == UIUserInterfaceStyleDark ? 1.0 : 0.0)
                                                         alpha:(adaptiveStyle == UIUserInterfaceStyleDark ? 0.20 : 0.12)].CGColor;
            CGFloat targetRadius = CGRectGetHeight(target) / 2.0;
            if (pill.alpha < 0.01) {
                pill.frame = target;
                pill.layer.cornerRadius = targetRadius;
                [UIView animateWithDuration:0.20 animations:^{ pill.alpha = 1.0; }];
            } else if (!CGRectEqualToRect(pill.frame, target) ||
                       fabs(pill.layer.cornerRadius - targetRadius) > 0.25) {
                [UIView animateWithDuration:0.34 delay:0.0
                    usingSpringWithDamping:0.84 initialSpringVelocity:0.0
                    options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                    animations:^{
                        pill.frame = target;
                        pill.layer.cornerRadius = targetRadius;
                    } completion:nil];
            }
        }
    }
}

static void DKCompatApplyTopBar(UIView *container);
static void DKCompatApplyBottomBar(UIView *bar);
static void DKCompatScheduleBottomPostLayoutRefresh(UIView *bar) {
    if (!bar || !bar.window || objc_getAssociatedObject(bar, &kDKCompatBottomPostLayoutKey)) return;
    NSObject *token = [NSObject new];
    objc_setAssociatedObject(bar, &kDKCompatBottomPostLayoutKey, token, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakBar = bar;
    // Read the tab buttons again after UIKit and Douyin finish the current layout
    // transaction. Their frames can still be stale inside the parent's layoutSubviews.
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *strongBar = weakBar;
        if (!strongBar || objc_getAssociatedObject(strongBar, &kDKCompatBottomPostLayoutKey) != token) return;
        objc_setAssociatedObject(strongBar, &kDKCompatBottomPostLayoutKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (strongBar.window) DKCompatApplyBottomBar(strongBar);
    });
}


static void DKCompatRetryLayout(UIView *host, const void *key, BOOL topBar, NSUInteger attempt) {
    static const NSTimeInterval delays[] = { 0.05, 0.12, 0.25, 0.50, 0.90 };
    if (!host || attempt >= sizeof(delays) / sizeof(delays[0])) {
        if (host) objc_setAssociatedObject(host, key, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    __weak UIView *weakHost = host;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delays[attempt] * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIView *strongHost = weakHost;
        if (!strongHost) return;
        // Re-read geometry after each stage of Douyin's lazy view construction.
        if (topBar) DKCompatApplyTopBar(strongHost);
        else DKCompatApplyBottomBar(strongHost);
        if (attempt + 1 >= sizeof(delays) / sizeof(delays[0])) {
            objc_setAssociatedObject(strongHost, key, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else {
            DKCompatRetryLayout(strongHost, key, topBar, attempt + 1);
        }
    });
}

static void DKCompatScheduleLayoutRetry(UIView *host, const void *key, BOOL topBar) {
    if (!host || !host.window || objc_getAssociatedObject(host, key)) return;
    objc_setAssociatedObject(host, key, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DKCompatRetryLayout(host, key, topBar, 0);
}

static UIView *DKCompatFindAncestorNamed(UIView *view, NSString *className) {
    for (UIView *current = view; current; current = current.superview) {
        if ([NSStringFromClass(current.class) containsString:className]) return current;
    }
    return nil;
}

%group DKCompatGlassHooks

// Resolve the real host from the hit-tested view. Douyin's navigation items can
// be driven by gesture recognizers/custom views rather than UIControl actions.
static void DKCompatRefreshBarsFromHitView(UIView *hitView) {
    if (!hitView) return;
    UIView *top = DKCompatFindAncestorNamed(hitView, @"AWEFeedTopBarContainer");
    UIView *bottom = DKCompatFindAncestorNamed(hitView, @"AWENormalModeTabBar");
    if (top) DKCompatApplyTopBar(top);
    if (bottom) DKCompatApplyBottomBar(bottom);
}

static void DKCompatScheduleBarsRefresh(UIView *hitView) {
    __weak UIView *weakHitView = hitView;
    // Let Douyin finish updating its selected/status properties first. Two passes
    // cover both synchronous and deferred page/tab state changes.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.04 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        DKCompatRefreshBarsFromHitView(weakHitView);
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.16 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        DKCompatRefreshBarsFromHitView(weakHitView);
    });
}

// Keep this narrow to the actual touch target; no global UIView layout swizzling.
%hook UIApplication
- (void)sendEvent:(UIEvent *)event {
    %orig;
    NSSet<UITouch *> *touches = event.allTouches;
    for (UITouch *touch in touches) {
        if (touch.phase == UITouchPhaseEnded) {
            UIView *hitView = touch.view;
            if (hitView) DKCompatScheduleBarsRefresh(hitView);
        }
    }
}
%end

// Retain UIControl coverage for controls that dispatch actions without a normal touch.
%hook UIControl
- (void)sendAction:(SEL)action to:(id)target forEvent:(UIEvent *)event {
    %orig;
    DKCompatScheduleBarsRefresh((UIView *)self);
}
%end

%hook AWEFeedTopBarContainer
- (void)layoutSubviews { %orig; DKCompatApplyTopBar((UIView *)self); }
- (void)didMoveToWindow { %orig; if (((UIView *)self).window) { DKCompatApplyTopBar((UIView *)self); DKCompatScheduleLayoutRetry((UIView *)self, &kDKCompatTopRetryKey, YES); } }
%end
%hook AWENormalModeTabBar
- (void)layoutSubviews { %orig; DKCompatApplyBottomBar((UIView *)self); DKCompatScheduleBottomPostLayoutRefresh((UIView *)self); }
- (void)didMoveToWindow { %orig; if (((UIView *)self).window) { DKCompatApplyBottomBar((UIView *)self); DKCompatScheduleLayoutRetry((UIView *)self, &kDKCompatBottomRetryKey, NO); } }
%end
%end

%ctor {
    if (@available(iOS 14.0, *)) {
        if (!DKGlassOSAvailable()) {
            // Enable compatibility glass on first install; preserve explicit user choices.
            NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
            if (![defaults objectForKey:DKKeyTopBarGlass]) {
                [defaults setBool:YES forKey:DKKeyTopBarGlass];
            }
            if (![defaults objectForKey:DKKeyGlassTabBar]) {
                [defaults setBool:YES forKey:DKKeyGlassTabBar];
            }
            [defaults synchronize];
            %init(DKCompatGlassHooks);
        }
    }
}

// Called by the shared settings callback so iOS 18 sliders update immediately.
void DKCompatGlassRefreshBottomBar(void) {
    UIView *bar = gDKCompatBottomBar;
    if (!bar) return;
    [bar setNeedsLayout];
    [bar layoutIfNeeded];
}

// CI: rebuild the isolated iOS 18 glass test package from this exact source revision.
