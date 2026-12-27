// The functions of Vulkan that native/gpu.c uses. A part of that file.
// ── The functions of Vulkan ─────────────────────────────────────────────────────────────

#define OF_INSTANCE(F) F(DestroyInstance) F(EnumeratePhysicalDevices) F(GetPhysicalDeviceProperties) F(GetPhysicalDeviceProperties2) F(GetPhysicalDeviceMemoryProperties) \
    F(GetPhysicalDeviceQueueFamilyProperties) F(GetPhysicalDeviceFeatures) F(EnumerateDeviceExtensionProperties) F(CreateDevice) F(GetDeviceProcAddr) F(GetPhysicalDeviceFormatProperties)
#define OF_DEVICE(F) F(DestroyDevice) F(GetDeviceQueue) F(DeviceWaitIdle) F(CreateBuffer) F(DestroyBuffer) F(GetBufferMemoryRequirements) F(AllocateMemory) F(FreeMemory) F(BindBufferMemory) \
    F(MapMemory) F(CreateImage) F(DestroyImage) F(GetImageMemoryRequirements) F(BindImageMemory) F(CreateImageView) F(DestroyImageView) F(CreateSampler) F(DestroySampler) \
    F(CreateDescriptorSetLayout) F(DestroyDescriptorSetLayout) F(CreateDescriptorPool) F(DestroyDescriptorPool) F(AllocateDescriptorSets) F(UpdateDescriptorSets) F(CreatePipelineLayout) \
    F(DestroyPipelineLayout) F(CreatePipelineCache) F(DestroyPipelineCache) F(GetPipelineCacheData) F(CreateShaderModule) F(DestroyShaderModule) F(CreateComputePipelines) F(CreateGraphicsPipelines) F(DestroyPipeline) F(CreateRenderPass) F(DestroyRenderPass) \
    F(CreateFramebuffer) F(DestroyFramebuffer) F(CreateCommandPool) F(DestroyCommandPool) F(AllocateCommandBuffers) F(BeginCommandBuffer) F(EndCommandBuffer) F(ResetCommandBuffer) \
    F(CmdBindPipeline) F(CmdBindDescriptorSets) F(CmdPushConstants) F(CmdDispatch) F(CmdDispatchIndirect) F(CmdPipelineBarrier) F(CmdFillBuffer) F(CmdBeginRenderPass) F(CmdEndRenderPass) \
    F(CmdDraw) F(CmdSetViewport) F(CmdSetScissor) F(CmdResetQueryPool) F(CmdWriteTimestamp) F(CmdCopyImageToBuffer) F(CreateQueryPool) F(DestroyQueryPool) \
    F(GetQueryPoolResults) F(CreateFence) F(DestroyFence) F(WaitForFences) F(ResetFences) F(CreateSemaphore) F(DestroySemaphore) F(QueueSubmit)
#define OF_SCREEN(F) F(CreateSwapchainKHR) F(DestroySwapchainKHR) F(GetSwapchainImagesKHR) F(AcquireNextImageKHR) F(QueuePresentKHR)
#define DECLARE(name) static PFN_vk##name vk##name;
OF_INSTANCE(DECLARE) OF_DEVICE(DECLARE) OF_SCREEN(DECLARE)
DECLARE(GetInstanceProcAddr) DECLARE(CreateInstance) DECLARE(EnumerateInstanceVersion) DECLARE(DestroySurfaceKHR)
DECLARE(GetPhysicalDeviceSurfaceSupportKHR) DECLARE(GetPhysicalDeviceSurfaceCapabilitiesKHR) DECLARE(GetPhysicalDeviceSurfaceFormatsKHR)
DECLARE(GetPastPresentationTimingGOOGLE) DECLARE(GetRefreshCycleDurationGOOGLE)

enum { SLOTS = 3, STAMPS = 64, IMAGES = 8, BUFFERS = 11, CAMERAS = 13, MORE_BUFFERS = 14, LAST_BUFFER = 18, EYES = 64, EYE = 224, PIPES = 48, PUSH = 112 };
enum { AT_PICTURE_WRITE = 11, AT_PICTURE_READ = 12 };

static struct {
    void *library;
    VkInstance instance;
    VkPhysicalDevice chip;
    VkDevice device;
    VkQueue queue;
    uint32_t family, stamp_bits;
    float stamp_step;                                              // nanoseconds
    VkPhysicalDeviceProperties about;
    VkPhysicalDeviceMemoryProperties memory;
    char driver[600];
    bool has_timing;
    VkDescriptorSetLayout set_layout;
    VkPipelineLayout layout;
    VkPipelineCache kept;                                          // finished programs of the last start
    size_t kept_size;
    bool together;                                                 // k_pipe only writes the names down, k_pipes_ready makes all of them
    VkDescriptorPool pool;
    VkDescriptorSet set;
    VkSampler smooth;
    VkCommandPool commands;
    VkQueryPool stamps;
    struct { VkCommandBuffer cmd; VkFence done; VkSemaphore ready; uint32_t stamps; bool busy, timed, shown; double start, cpu; } slot[SLOTS];
    int now;                                                       // the slot that is being filled
    double ms[STAMPS];
    uint32_t ms_count;
    struct { VkBuffer buffer; VkDeviceMemory memory; uint8_t *mapped; uint64_t size; } buffers[LAST_BUFFER + 1];      // 0 to 10, 13, and from 14 on
    struct Image { VkImage image; VkDeviceMemory memory; VkImageView view; } picture, last;
    uint32_t width, height, last_width, last_height;
    VkRenderPass last_pass, screen_pass;
    VkFramebuffer last_frame;
    struct { char name[24]; VkPipeline pipe; } pipes[PIPES];
    // the screen
    VkSurfaceKHR surface;
    VkSwapchainKHR chain;
    VkFormat screen_format;
    uint32_t screen_width, screen_height, image_count, image, shown_id;
    VkImage images[IMAGES];
    VkImageView views[IMAGES];
    VkFramebuffer frames[IMAGES];
    VkSemaphore finished[IMAGES];
    int64_t shown[4096];                                           // when pictures really reached the screen, nanoseconds
    uint32_t shown_count, shown_read, shown_from;                  // shown_from: pictures up to this one do not count
    uint64_t refresh;                                              // what the screen says about itself, nanoseconds for a picture
} g;

typedef struct { const char *name; const uint32_t *code; size_t size; } Shader;
#include "shaders.inc"                                             // made by scripts/build.py from shaders/

static bool ok(VkResult r, const char *what) {
    if (r == VK_SUCCESS) return true;
    trouble("%s: Vulkan says %d", what, (int)r);
    return false;
}

double k_now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec + (double)t.tv_nsec * 1e-9; }
void k_sleep(double s) { struct timespec t = { (time_t)s, (long)((s - (double)(time_t)s) * 1e9) }; nanosleep(&t, NULL); }
