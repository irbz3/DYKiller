// DKCompatGlassView.m — native UIKit blur for Frosted mode; custom styling only for Clear mode.
#import "DKCompatGlassView.h"
#import <QuartzCore/QuartzCore.h>

@implementation DKCompatGlassView {
    UIVisualEffectView *_blurView;
    UIViewPropertyAnimator *_materialAnimator;
}

- (instancetype)initWithClear:(BOOL)clear {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    self.userInteractionEnabled = NO;
    self.backgroundColor = UIColor.clearColor;
    self.opaque = NO;
    self.layer.masksToBounds = YES;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.cornerRadius = 18.0;
    _clear = clear;
    _adaptiveStyle = UIUserInterfaceStyleUnspecified;

    _blurView = [[UIVisualEffectView alloc] initWithEffect:[self blurEffectForMode]];
    _blurView.userInteractionEnabled = NO;
    _blurView.frame = self.bounds;
    _blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _blurView.layer.masksToBounds = YES;
    _blurView.layer.cornerCurve = kCACornerCurveContinuous;
    _blurView.layer.cornerRadius = self.layer.cornerRadius;
    _blurView.alpha = 1.0;
    [self addSubview:_blurView];
    self.layer.borderWidth = 0.7;
    [self updateEdgeContourForTraits:_blurView.traitCollection];
    [self updateModeLayers];
    [self applyAppearanceForTraits:_blurView.traitCollection];
    return self;
}

- (UIBlurEffect *)blurEffectForMode {
    UIBlurEffectStyle style = _clear ? UIBlurEffectStyleSystemUltraThinMaterial
                                    : UIBlurEffectStyleSystemMaterial;
    return [UIBlurEffect effectWithStyle:style];
}

- (void)animateMaterialIn {
    [_materialAnimator stopAnimation:YES];
    UIBlurEffect *target = [self blurEffectForMode];
    _blurView.effect = nil;
    _materialAnimator = [[UIViewPropertyAnimator alloc] initWithDuration:0.18
        curve:UIViewAnimationCurveEaseOut animations:^{
            self->_blurView.effect = target;
        }];
    [_materialAnimator startAnimation];
}

- (void)animateMaterialOutWithCompletion:(void (^)(void))completion {
    [_materialAnimator stopAnimation:YES];
    _materialAnimator = [[UIViewPropertyAnimator alloc] initWithDuration:0.16
        curve:UIViewAnimationCurveEaseOut animations:^{
            self->_blurView.effect = nil;
        }];
    if (completion) {
        [_materialAnimator addCompletion:^(__unused UIViewAnimatingPosition position) {
            completion();
        }];
    }
    [_materialAnimator startAnimation];
}

- (void)updateModeLayers {
    // Keep one live UIKit material view; no separate tint, sheen, or edge overlay.
}

- (void)updateEdgeContourForTraits:(UITraitCollection *)traits {
    BOOL dark = traits.userInterfaceStyle == UIUserInterfaceStyleDark;
    UIColor *edge = [UIColor colorWithWhite:1.0 alpha:(dark ? 0.30 : 0.48)];
    self.layer.borderColor = edge.CGColor;
    self.layer.borderWidth = 0.7;
}

- (void)applyAppearanceForTraits:(UITraitCollection *)traits {
    [self updateEdgeContourForTraits:traits ?: _blurView.traitCollection];
}

- (void)setAdaptiveStyle:(UIUserInterfaceStyle)adaptiveStyle {
    if (_adaptiveStyle == adaptiveStyle) return;
    _adaptiveStyle = adaptiveStyle;
    // Infer the backdrop's visual polarity from the live tab-button ink and apply
    // that appearance to the material itself. Light icons/text imply a dark surface:
    // force UIKit's dark material instead of leaving a milky light material in place.
    _blurView.overrideUserInterfaceStyle = adaptiveStyle;
    [self applyAppearanceForTraits:_blurView.traitCollection];
}

- (void)setClear:(BOOL)clear {
    if (_clear == clear) return;
    _clear = clear;
    // Cross-fade the live UIKit material when switching Frosted/Clear modes;
    // do not fade the effect view's alpha, which can destabilize its backdrop.
    [self animateMaterialIn];
    [self updateModeLayers];
    [self applyAppearanceForTraits:_blurView.traitCollection];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (!previousTraitCollection ||
        [self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previousTraitCollection]) {
        [self applyAppearanceForTraits:_blurView.traitCollection];
    }
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self applyAppearanceForTraits:_blurView.traitCollection];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _blurView.frame = self.bounds;
    _blurView.layer.cornerRadius = self.layer.cornerRadius;
}
@end

// CI validation: compile the isolated native-material transition changes on this PR revision.
