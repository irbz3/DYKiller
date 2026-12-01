// DKCompatGlassView.m — live UIKit backdrop blur with dark smoked-glass tint and restrained specular edges.
#import "DKCompatGlassView.h"
#import <QuartzCore/QuartzCore.h>

@implementation DKCompatGlassView {
    UIVisualEffectView *_blurView;
    UIView *_tintView;
    CAGradientLayer *_tintGradient;
    CAGradientLayer *_sheenGradient;
    CAShapeLayer *_innerRim;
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

    // A dark translucent glaze gives the live system blur the charcoal appearance
    // seen in the supplied music-player and Telegram dock references.
    _tintView = [[UIView alloc] initWithFrame:self.bounds];
    _tintView.userInteractionEnabled = NO;
    _tintView.opaque = NO;
    _tintView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tintView.layer.cornerCurve = kCACornerCurveContinuous;
    _tintView.layer.cornerRadius = self.layer.cornerRadius;
    _tintView.clipsToBounds = YES;
    [self addSubview:_tintView];

    _tintGradient = [CAGradientLayer layer];
    _tintGradient.startPoint = CGPointMake(0.5, 0.0);
    _tintGradient.endPoint = CGPointMake(0.5, 1.0);
    [_tintView.layer addSublayer:_tintGradient];

    // One restrained top reflection, not a separate bright white glass sheet.
    _sheenGradient = [CAGradientLayer layer];
    _sheenGradient.startPoint = CGPointMake(0.5, 0.0);
    _sheenGradient.endPoint = CGPointMake(0.5, 1.0);
    _sheenGradient.locations = @[@0.0, @0.42, @1.0];
    [self.layer addSublayer:_sheenGradient];

    _innerRim = [CAShapeLayer layer];
    _innerRim.fillColor = UIColor.clearColor.CGColor;
    _innerRim.lineWidth = 0.7;
    _innerRim.frame = self.bounds;
    [self.layer addSublayer:_innerRim];

    self.layer.borderWidth = 0.65;
    [self updateModeLayers];
    [self updateEdgeContourForTraits:_blurView.traitCollection];
    [self applyAppearanceForTraits:_blurView.traitCollection];
    return self;
}

- (UIBlurEffect *)blurEffectForMode {
    // Frosted remains the stronger native material. Clear uses a thinner live
    // backdrop so more of the content beneath the smoked glass remains visible.
    UIBlurEffectStyle style = _clear ? UIBlurEffectStyleSystemThinMaterial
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
    UITraitCollection *traits = _blurView.traitCollection;
    BOOL dark = _adaptiveStyle == UIUserInterfaceStyleDark ||
        (_adaptiveStyle == UIUserInterfaceStyleUnspecified &&
         traits.userInterfaceStyle == UIUserInterfaceStyleDark);

    // Keep the surface charcoal rather than milky white. Clear is lighter and
    // more transparent; Frosted is denser while retaining the same live backdrop.
    CGFloat top = _clear ? (dark ? 0.25 : 0.19) : (dark ? 0.38 : 0.29);
    CGFloat middle = _clear ? (dark ? 0.17 : 0.13) : (dark ? 0.29 : 0.22);
    CGFloat bottom = _clear ? (dark ? 0.30 : 0.23) : (dark ? 0.42 : 0.32);
    _tintGradient.colors = @[
        (id)[UIColor colorWithWhite:0.015 alpha:top].CGColor,
        (id)[UIColor colorWithWhite:0.035 alpha:middle].CGColor,
        (id)[UIColor colorWithWhite:0.0 alpha:bottom].CGColor
    ];
    _sheenGradient.colors = @[
        (id)[UIColor colorWithWhite:1.0 alpha:(dark ? 0.13 : 0.10)].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.025].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor
    ];
    _innerRim.strokeColor = [UIColor colorWithWhite:1.0 alpha:(dark ? 0.11 : 0.08)].CGColor;
    [self setNeedsLayout];
}

- (void)updateEdgeContourForTraits:(UITraitCollection *)traits {
    BOOL dark = _adaptiveStyle == UIUserInterfaceStyleDark ||
        (_adaptiveStyle == UIUserInterfaceStyleUnspecified &&
         traits.userInterfaceStyle == UIUserInterfaceStyleDark);
    UIColor *edge = [UIColor colorWithWhite:1.0 alpha:(dark ? 0.25 : 0.16)];
    self.layer.borderColor = edge.CGColor;
    self.layer.borderWidth = 0.65;
}

- (void)applyAppearanceForTraits:(UITraitCollection *)traits {
    [self updateModeLayers];
    [self updateEdgeContourForTraits:traits ?: _blurView.traitCollection];
}

- (void)setAdaptiveStyle:(UIUserInterfaceStyle)adaptiveStyle {
    if (_adaptiveStyle == adaptiveStyle) return;
    _adaptiveStyle = adaptiveStyle;
    _blurView.overrideUserInterfaceStyle = adaptiveStyle;
    [self applyAppearanceForTraits:_blurView.traitCollection];
}

- (void)setClear:(BOOL)clear {
    if (_clear == clear) return;
    _clear = clear;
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
    _tintView.frame = self.bounds;
    _tintView.layer.cornerRadius = self.layer.cornerRadius;
    _tintGradient.frame = _tintView.bounds;
    _sheenGradient.frame = self.bounds;
    _innerRim.frame = self.bounds;
    CGRect inset = CGRectInset(self.bounds, 0.8, 0.8);
    _innerRim.path = [UIBezierPath bezierPathWithRoundedRect:inset
                                               cornerRadius:MAX(0.0, self.layer.cornerRadius - 0.8)].CGPath;
}
@end
