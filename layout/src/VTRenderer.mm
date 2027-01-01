// VTRenderer.m — ImGui + Metal HUD renderer
// requires libs/imgui (docking branch, v1.90.x) with backends/imgui_impl_metal.{h,mm}
#import "VTRenderer.h"
#import "VTConfig.h"
#include "cheat/esp.h"
#include "cheat/game.h"
#include "imgui.h"
#include "backends/imgui_impl_metal.h"

@interface VTRendererView () {
    id<MTLDevice>       _device;
    id<MTLCommandQueue> _queue;
    MTLRenderPassDescriptor *_pass;
}
@end

@implementation VTRendererView

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _device = MTLCreateSystemDefaultDevice();
    _queue  = [_device newCommandQueue];

    MTKView *v = [[MTKView alloc] initWithFrame:self.bounds device:_device];
    v.delegate = self;
    v.opaque = NO;
    v.backgroundColor = UIColor.clearColor;
    v.clearColor = MTLClearColorMake(0, 0, 0, 0);
    v.paused = NO;
    v.preferredFramesPerSecond = 60;
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:v];
    _mtkView = v;

    IMGUI_CHECKVERSION();
    ImGui::CreateContext();
    ImGuiIO &io = ImGui::GetIO();
    io.IniFilename = nullptr;
    ImGui::StyleColorsDark();
    ImGui_ImplMetal_Init(_device);
    return self;
}

- (void)drawInMTKView:(MTKView *)view {
    id<MTLCommandBuffer> cmd = [_queue commandBuffer];
    MTLRenderPassDescriptor *pass = view.currentRenderPassDescriptor;
    if (!pass) return;

    id<CAMetalDrawable> drawable = view.currentDrawable;
    pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
    pass.colorAttachments[0].loadAction = MTLLoadActionClear;

    id<MTLRenderCommandEncoder> enc = [cmd renderCommandEncoderWithDescriptor:pass];
    ImGui_ImplMetal_NewFrame(pass);
    ImGui::NewFrame();

    // HUD draw (ESP boxes / names / health from the game)
    esp::draw(view.bounds.size.width, view.bounds.size.height);

    ImGui::Render();
    ImGui_ImplMetal_RenderDrawData(ImGui::GetDrawData(), cmd, enc);
    [enc endEncoding];
    [cmd presentDrawable:drawable];
    [cmd commit];
}

- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size { }
@end
