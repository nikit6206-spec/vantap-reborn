// VTRenderer.h — MTKView + Dear ImGui overlay renderer (recovered SUB_07535734 + MetalContext)
#import <MetalKit/MetalKit.h>

@interface VTRendererView : UIView <MTKViewDelegate>
@property (nonatomic, readonly) MTKView *mtkView;
@end
