// DKCompatGlassView.m — static iOS 18 frosted and clear smoked-glass renderers.
#import "DKCompatGlassView.h"
#import <QuartzCore/QuartzCore.h>

@implementation DKCompatGlassView {
    UIVisualEffectView *_blurView;
    UIView *_tintView;
    CAGradientLayer *_tintGradient;
    CAShapeLayer *_innerRim;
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

    _blurView = [[UIVisualEffectView alloc] initWithEffect:nil];
    _blurView.userInteractionEnabled = NO;
    _blurView.frame = self.bounds;
    _blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _blurView.layer.masksToBounds = YES;
    _blurView.layer.cornerCurve = kCACornerCurveContinuous;
    _blurView.layer.cornerRadius = self.layer.cornerRadius;
    _blurView.alpha = 1.0;
    [self addSubview:_blurView];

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

    _innerRim = [CAShapeLayer layer];
    _innerRim.fillColor = UIColor.clearColor.CGColor;
    _innerRim.lineWidth = 0.7;
    [self.layer addSublayer:_innerRim];

    [self updateModeLayers];
    [self applyAppearanceForTraits:_blurView.traitCollection];
    [self setNeedsLayout];
    return self;
}

- (UIBlurEffect *)blurEffectForMode {
    // ThickMaterial is the native live UIKit blur, not a tinted translucent overlay.
    // It gives the Frosted preset enough diffusion to visibly soften video and text
    // behind the dock while retaining Apple's system material behavior.
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
}

- (void)animateMaterialIn {
    // Static material: show immediately without a fade or property animator.
    self.alpha = 1.0;
    _blurView.effect = _clear ? nil : [self blurEffectForMode];
}

- (void)animateMaterialOutWithCompletion:(void (^)(void))completion {
    // Static material: hide immediately and finish removal synchronously.
    self.alpha = 0.0;
    if (!_clear) _blurView.effect = nil;
    if (completion) completion();
}

- (void)updateModeLayers {
    UITraitCollection *traits = _blurView.traitCollection;
    BOOL dark = _adaptiveStyle == UIUserInterfaceStyleDark ||
        (_adaptiveStyle == UIUserInterfaceStyleUnspecified && traits.userInterfaceStyle == UIUserInterfaceStyleDark);

    if (!_clear) {
        // Frosted is the native iOS material only: no outline and no glass-sheen
        // overlay. Keep only a very light charcoal bias so the actual blur remains visible.
        _tintGradient.colors = @[
            (id)[UIColor colorWithWhite:0.0 alpha:(dark ? 0.07 : 0.10)].CGColor,
            (id)[UIColor colorWithWhite:0.0 alpha:(dark ? 0.11 : 0.14)].CGColor
        ];
        _innerRim.hidden = YES;
        self.layer.borderWidth = 0.0;
    } else {
        // Clear mode has no UIVisualEffectView blur or artificial highlight layer; keep it static.
        // Keep the author's dark translucent base and restrained glass rim.
        _tintGradient.colors = @[
            (id)[UIColor colorWithWhite:0.015 alpha:(dark ? 0.16 : 0.12)].CGColor,
            (id)[UIColor colorWithWhite:0.0 alpha:(dark ? 0.23 : 0.17)].CGColor,
            (id)[UIColor colorWithWhite:0.0 alpha:(dark ? 0.28 : 0.21)].CGColor
        ];
        _innerRim.hidden = NO;
        _innerRim.strokeColor = [UIColor colorWithWhite:1.0 alpha:(dark ? 0.24 : 0.18)].CGColor;
        self.layer.borderWidth = 0.0;
    }
    [self setNeedsLayout];
}

- (void)applyAppearanceForTraits:(UITraitCollection *)traits {
    [self updateModeLayers];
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
    // Switch the material immediately; do not animate mode changes.
    _blurView.effect = clear ? nil : [self blurEffectForMode];
    [self updateModeLayers];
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
    _innerRim.frame = self.bounds;
    CGRect inset = CGRectInset(self.bounds, 0.8, 0.8);
    _innerRim.path = [UIBezierPath bezierPathWithRoundedRect:inset
        cornerRadius:MAX(0.0, self.layer.cornerRadius - 0.8)].CGPath;
}
@end
