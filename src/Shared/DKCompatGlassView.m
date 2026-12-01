// DKCompatGlassView.m — distinct native frosted and clear smoked-glass renderers.
#import "DKCompatGlassView.h"
#import <QuartzCore/QuartzCore.h>

@implementation DKCompatGlassView {
    UIVisualEffectView *_blurView;
    UIView *_tintView;
    CAGradientLayer *_tintGradient;
    CAGradientLayer *_sheenGradient;
    CAShapeLayer *_innerRim;
    UIViewPropertyAnimator *_materialAnimator;
    BOOL _materialVisible;
    BOOL _materialTransitioningIn;
    BOOL _materialTransitioningOut;
    NSUInteger _transitionGeneration;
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

    _sheenGradient = [CAGradientLayer layer];
    _sheenGradient.startPoint = CGPointMake(0.5, 0.0);
    _sheenGradient.endPoint = CGPointMake(0.5, 1.0);
    _sheenGradient.locations = @[@0.0, @0.35, @1.0];
    [self.layer addSublayer:_sheenGradient];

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
    // Idempotent: layoutSubviews/didMoveToWindow may request the same entrance
    // more than once. Never cancel and restart an entrance already in progress.
    if (_materialVisible || _materialTransitioningIn) return;
    _transitionGeneration++;
    NSUInteger generation = _transitionGeneration;
    _materialTransitioningOut = NO;
    [_materialAnimator stopAnimation:YES];
    _materialTransitioningIn = YES;
    if (_clear) {
        _blurView.effect = nil;
        [_tintView.layer removeAnimationForKey:@"dk.clear.disappear"];
        CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
        fade.fromValue = @0.55;
        fade.toValue = @1.0;
        fade.duration = 0.24;
        fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [_tintView.layer addAnimation:fade forKey:@"dk.clear.appear"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (self->_transitionGeneration != generation) return;
            self->_materialTransitioningIn = NO;
            self->_materialVisible = YES;
        });
        return;
    }
    _blurView.effect = nil;
    _materialAnimator = [[UIViewPropertyAnimator alloc] initWithDuration:0.30
        curve:UIViewAnimationCurveEaseInOut animations:^{
            self->_blurView.effect = [self blurEffectForMode];
        }];
    [_materialAnimator addCompletion:^(__unused UIViewAnimatingPosition position) {
        if (self->_transitionGeneration != generation) return;
        self->_materialTransitioningIn = NO;
        self->_materialVisible = YES;
    }];
    [_materialAnimator startAnimation];
}

- (void)animateMaterialOutWithCompletion:(void (^)(void))completion {
    if (_materialTransitioningOut) return;
    _transitionGeneration++;
    NSUInteger generation = _transitionGeneration;
    _materialTransitioningIn = NO;
    _materialTransitioningOut = YES;
    [_materialAnimator stopAnimation:YES];
    if (_clear) {
        [_tintView.layer removeAnimationForKey:@"dk.clear.appear"];
        CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
        fade.fromValue = @1.0;
        fade.toValue = @0.0;
        fade.duration = 0.20;
        fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [_tintView.layer addAnimation:fade forKey:@"dk.clear.disappear"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.21 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (self->_transitionGeneration != generation) return;
            self->_materialTransitioningOut = NO;
            self->_materialVisible = NO;
            if (completion) completion();
        });
        return;
    }
    _materialAnimator = [[UIViewPropertyAnimator alloc] initWithDuration:0.24
        curve:UIViewAnimationCurveEaseInOut animations:^{
            self->_blurView.effect = nil;
        }];
    [_materialAnimator addCompletion:^(__unused UIViewAnimatingPosition position) {
        if (self->_transitionGeneration != generation) return;
        self->_materialTransitioningOut = NO;
        self->_materialVisible = NO;
        if (completion) completion();
    }];
    [_materialAnimator startAnimation];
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
        _sheenGradient.hidden = YES;
        _innerRim.hidden = YES;
        self.layer.borderWidth = 0.0;
    } else {
        // Clear mode deliberately has NO UIVisualEffectView blur. It is a smoked,
        // translucent surface with a restrained reflection and glass rim instead.
        _tintGradient.colors = @[
            (id)[UIColor colorWithWhite:0.015 alpha:(dark ? 0.16 : 0.12)].CGColor,
            (id)[UIColor colorWithWhite:0.0 alpha:(dark ? 0.23 : 0.17)].CGColor,
            (id)[UIColor colorWithWhite:0.0 alpha:(dark ? 0.28 : 0.21)].CGColor
        ];
        _sheenGradient.hidden = NO;
        _sheenGradient.colors = @[
            (id)[UIColor colorWithWhite:1.0 alpha:(dark ? 0.15 : 0.12)].CGColor,
            (id)[UIColor colorWithWhite:1.0 alpha:0.035].CGColor,
            (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor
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
    // Invalidate callbacks from the previous mode before starting the new one.
    _transitionGeneration++;
    _materialVisible = NO;
    _materialTransitioningIn = NO;
    _materialTransitioningOut = NO;
    [_materialAnimator stopAnimation:YES];
    [_tintView.layer removeAnimationForKey:@"dk.clear.appear"];
    [_tintView.layer removeAnimationForKey:@"dk.clear.disappear"];
    _blurView.effect = nil;
    [self updateModeLayers];
    [self animateMaterialIn];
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
    if (!_clear && self.window && !_materialVisible && !_materialTransitioningIn && !_materialTransitioningOut) [self animateMaterialIn];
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
