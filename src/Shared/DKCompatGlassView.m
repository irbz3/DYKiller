// DKCompatGlassView.m — native UIKit blur for Frosted mode; custom styling only for Clear mode.
#import "DKCompatGlassView.h"
#import <QuartzCore/QuartzCore.h>

@implementation DKCompatGlassView {
    UIVisualEffectView *_blurView;
    UIView *_tintView;
    CAGradientLayer *_sheenLayer;
    CAShapeLayer *_edgeLayer;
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

    _blurView = [[UIVisualEffectView alloc] initWithEffect:[self blurEffectForMode]];
    _blurView.userInteractionEnabled = NO;
    _blurView.frame = self.bounds;
    _blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _blurView.layer.masksToBounds = YES;
    _blurView.layer.cornerCurve = kCACornerCurveContinuous;
    _blurView.layer.cornerRadius = self.layer.cornerRadius;
    // Apple explicitly recommends keeping UIVisualEffectView and its ancestors at alpha 1.
    _blurView.alpha = 1.0;
    [self addSubview:_blurView];

    // These decorative layers are used only by Clear mode. Frosted mode is
    // intentionally just Apple's live UIKit material, with no fake overlay.
    _tintView = [[UIView alloc] initWithFrame:self.bounds];
    _tintView.userInteractionEnabled = NO;
    _tintView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_tintView];

    _sheenLayer = [CAGradientLayer layer];
    _sheenLayer.startPoint = CGPointMake(0.5, 0.0);
    _sheenLayer.endPoint = CGPointMake(0.5, 1.0);
    _sheenLayer.locations = @[@0.0, @0.20, @0.58, @1.0];
    [self.layer addSublayer:_sheenLayer];

    _edgeLayer = [CAShapeLayer layer];
    _edgeLayer.fillColor = UIColor.clearColor.CGColor;
    _edgeLayer.lineWidth = 0.8;
    [self.layer addSublayer:_edgeLayer];

    [self updateModeLayers];
    [self applyAppearanceForTraits:self.traitCollection];
    return self;
}

- (UIBlurEffect *)blurEffectForMode {
    // Frosted = Apple's adaptive thick material for a stronger native frosted-glass
    // appearance. Clear = Apple's ultra-thin material so the video/image remains visible.
    // Both modes are live UIVisualEffectView materials; neither uses a screenshot blur.
    UIBlurEffectStyle style = _clear ? UIBlurEffectStyleSystemUltraThinMaterial
                                    : UIBlurEffectStyleSystemThickMaterial;
    return [UIBlurEffect effectWithStyle:style];
}

- (void)updateModeLayers {
    BOOL showClearTreatment = _clear;
    _tintView.hidden = !showClearTreatment;
    _sheenLayer.hidden = !showClearTreatment;
    _edgeLayer.hidden = !showClearTreatment;
}

- (void)applyAppearanceForTraits:(UITraitCollection *)traits {
    if (!_clear) {
        // Native system material automatically adapts to light/dark appearance.
        // Do not add a tint, gradient, alpha wash, or custom edge to Frosted mode.
        _tintView.backgroundColor = UIColor.clearColor;
        return;
    }

    UIUserInterfaceStyle style = self.adaptiveStyle != UIUserInterfaceStyleUnspecified
        ? self.adaptiveStyle : traits.userInterfaceStyle;
    BOOL dark = style == UIUserInterfaceStyleDark;
    CGFloat washAlpha = 0.012;
    _tintView.backgroundColor = dark
        ? [UIColor colorWithWhite:0.0 alpha:washAlpha]
        : [UIColor colorWithWhite:1.0 alpha:washAlpha];

    UIColor *top = dark ? [UIColor colorWithWhite:1.0 alpha:0.20]
                        : [UIColor colorWithWhite:1.0 alpha:0.38];
    UIColor *mid = dark ? [UIColor colorWithWhite:1.0 alpha:0.045]
                        : [UIColor colorWithWhite:1.0 alpha:0.085];
    UIColor *bottom = dark ? [UIColor colorWithWhite:0.0 alpha:0.10]
                           : [UIColor colorWithWhite:1.0 alpha:0.01];
    _sheenLayer.colors = @[(__bridge id)top.CGColor, (__bridge id)mid.CGColor,
                           (__bridge id)UIColor.clearColor.CGColor, (__bridge id)bottom.CGColor];
    _edgeLayer.strokeColor = (dark ? [UIColor colorWithWhite:1.0 alpha:0.26]
                                   : [UIColor colorWithWhite:1.0 alpha:0.62]).CGColor;
}

- (void)setAdaptiveStyle:(UIUserInterfaceStyle)adaptiveStyle {
    if (_adaptiveStyle == adaptiveStyle) return;
    _adaptiveStyle = adaptiveStyle;
    [self applyAppearanceForTraits:self.traitCollection];
}

- (void)setClear:(BOOL)clear {
    if (_clear == clear) return;
    _clear = clear;
    _blurView.effect = [self blurEffectForMode];
    _blurView.alpha = 1.0;
    [self updateModeLayers];
    [self applyAppearanceForTraits:self.traitCollection];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (!previousTraitCollection ||
        [self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previousTraitCollection]) {
        [self applyAppearanceForTraits:self.traitCollection];
    }
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self applyAppearanceForTraits:self.traitCollection];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _blurView.frame = self.bounds;
    _blurView.layer.cornerRadius = self.layer.cornerRadius;
    _sheenLayer.frame = self.bounds;
    _sheenLayer.cornerRadius = self.layer.cornerRadius;
    _edgeLayer.frame = self.bounds;
    _edgeLayer.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 0.4, 0.4)
                                                 cornerRadius:MAX(0.0, self.layer.cornerRadius - 0.4)].CGPath;
}
@end
