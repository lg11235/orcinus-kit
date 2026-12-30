// The interface of OrcinusKit. Swift skips a header the Swift compiler wrote when there is no Swift module beside it, so this one is
// written by hand; it must say what OrcinusKit.swift says, where each member is explained.
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
__attribute__((swift_attr("@Sendable"))) @interface OKFilament : NSObject
@property (nonatomic, readonly, copy) NSString *preset, *colour;
- (instancetype)initWithPreset:(NSString *)preset colour:(NSString *)colour;
@end
__attribute__((swift_attr("@UIActor"))) @interface OKHost : NSObject
@property (class, nonatomic, readonly, strong) OKHost *shared;
@property (nonatomic, copy, nullable) void (^onPrint)(NSURL *);
@property (nonatomic, copy, nullable) void (^onClose)(void);
@property (nonatomic, readonly, copy) NSArray<NSString *> *notes;
@property (nonatomic, readonly, strong) UIViewController *viewController;
- (void)open:(NSArray<NSURL *> *)files printer:(NSString *)printer model:(NSString *)model bed:(NSString *)bed filaments:(NSArray<OKFilament *> *)filaments;
@end
NS_ASSUME_NONNULL_END
