// DKCompatGlassView.m — layered UIKit material fallback for iOS 18–25.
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

    [self buildMaterialLayers];
    [self applyAppearanceForTraits:self.traitCollection];
    return self;
}

- (void)buildMaterialLayers {
    UIBlurEffectStyle style = _clear ? UIBlurEffectStyleSystemUltraThinMaterial
                                    : UIBlurEffectStyleSystemThinMaterial;
    _blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:style]];
    _blurView.userInteractionEnabled = NO;
    _blurView.frame = self.bounds;
    _blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _blurView.layer.masksToBounds = YES;
    _blurView.layer.cornerCurve = kCACornerCurveContinuous;
    _blurView.layer.cornerRadius = self.layer.cornerRadius;
    // Do not fade the effect view: alpha 0.48 made Clear look like a flat overlay
    // and weakened the native backdrop sampling. The material style controls density.
    _blurView.alpha = 1.0;
    [self addSubview:_blurView];

    _tintView = [[UIView alloc] initWithFrame:self.bounds];
    _tintView.userInteractionEnabled = NO;
    _tintView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_tintView];

    _sheenLayer = [CAGradientLayer layer];
    _sheenLayer.startPoint = CGPointMake(0.5, 0.0);
    _sheenLayer.endPoint = CGPointMake(0.5, 1.0);
    _sheenLayer.locations = @[@0.0, @0.20, @0.58, @1.0];
    _sheenLayer.frame = self.bounds;
    _sheenLayer.cornerRadius = self.layer.cornerRadius;
    [self.layer addSublayer:_sheenLayer];

    _edgeLayer = [CAShapeLayer layer];
    _edgeLayer.fillColor = UIColor.clearColor.CGColor;
    _edgeLayer.lineWidth = 0.8;
    _edgeLayer.frame = self.bounds;
    [self.layer addSublayer:_edgeLayer];
}

- (void)applyAppearanceForTraits:(UITraitCollection *)traits {
    UIUserInterfaceStyle style = self.adaptiveStyle != UIUserInterfaceStyleUnspecified ? self.adaptiveStyle : traits.userInterfaceStyle;
    BOOL dark = style == UIUserInterfaceStyleDark;
    CGFloat washAlpha = _clear ? 0.018 : 0.045;
    UIColor *wash = dark ? [UIColor colorWithWhite:0.0 alpha:washAlpha]
                         : [UIColor colorWithWhite:1.0 alpha:washAlpha];
    _tintView.backgroundColor = wash;

    UIColor *top = dark ? [UIColor colorWithWhite:1.0 alpha:0.17]
                        : [UIColor colorWithWhite:1.0 alpha:0.34];
    UIColor *mid = dark ? [UIColor colorWithWhite:1.0 alpha:0.035]
                        : [UIColor colorWithWhite:1.0 alpha:0.075];
    UIColor *bottom = dark ? [UIColor colorWithWhite:0.0 alpha:0.12]
                           : [UIColor colorWithWhite:1.0 alpha:0.015];
    _sheenLayer.colors = @[(__bridge id)top.CGColor, (__bridge id)mid.CGColor,
                           (__bridge id)UIColor.clearColor.CGColor, (__bridge id)bottom.CGColor];
    _edgeLayer.strokeColor = (dark ? [UIColor colorWithWhite:1.0 alpha:0.24]
                                   : [UIColor colorWithWhite:1.0 alpha:0.58]).CGColor;
    _edgeLayer.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 0.4, 0.4)
                                                 cornerRadius:MAX(0.0, self.layer.cornerRadius - 0.4)].CGPath;
}

- (void)setAdaptiveStyle:(UIUserInterfaceStyle)adaptiveStyle {
    if (_adaptiveStyle == adaptiveStyle) return;
    _adaptiveStyle = adaptiveStyle;
    [self applyAppearanceForTraits:self.traitCollection];
}

- (void)setClear:(BOOL)clear {
    if (_clear == clear) return;
    _clear = clear;
    UIBlurEffectStyle style = clear ? UIBlurEffectStyleSystemUltraThinMaterial
                                    : UIBlurEffectStyleSystemThinMaterial;
    _blurView.effect = [UIBlurEffect effectWithStyle:style];
    _blurView.alpha = 1.0;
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
