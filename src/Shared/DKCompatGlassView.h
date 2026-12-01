// DKCompatGlassView.h — iOS 14–25 fallback renderer for DYKiller's glass surfaces.
#ifndef DKCompatGlassView_h
#define DKCompatGlassView_h
#import <UIKit/UIKit.h>

@interface DKCompatGlassView : UIView
@property (nonatomic, assign, getter=isClear) BOOL clear;
// Inferred from Douyin's live tab-item ink; unspecified falls back to system appearance.
@property (nonatomic, assign) UIUserInterfaceStyle adaptiveStyle;
- (instancetype)initWithClear:(BOOL)clear;
- (void)animateMaterialIn;
- (void)animateMaterialOutWithCompletion:(void (^)(void))completion;
@end

#endif
