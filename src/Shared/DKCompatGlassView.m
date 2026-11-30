// DKCompatGlassView.m — native UIKit blur for Frosted mode; custom styling only for Clear mode.
#import "DKCompatGlassView.h"
#import <QuartzCore/QuartzCore.h>

@implementation DKCompatGlassView {
    UIVisualEffectView *_blurView;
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

    // One live UIKit material view only. Do not stack tint, sheen, or edge
    // overlays above UIVisualEffectView: they can animate on separate timelines.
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
    // Both modes are represented by one native UIVisualEffectView. Clear is
    // SystemUltraThinMaterial; Frosted is SystemThickMaterial.
}

- (void)applyAppearanceForTraits:(UITraitCollection *)traits {
    // UIKit's adaptive materials handle light/dark appearance and backdrop sampling.
    // No separate tint/sheen/edge layer is allowed to animate independently.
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
}
@end
