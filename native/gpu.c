// The thin C layer of Stage 0: Vulkan. See gpu.h.
#define _GNU_SOURCE
#include "gpu.h"
#ifdef __ANDROID__
#define VK_USE_PLATFORM_ANDROID_KHR
#endif
#define VK_NO_PROTOTYPES
#include <vulkan/vulkan.h>
#include <dlfcn.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

char trouble_text[2048];
void trouble(const char *how, ...) {
    size_t n = strlen(trouble_text);
    va_list args;
    va_start(args, how);
    vsnprintf(trouble_text + n, sizeof trouble_text - n, how, args);
    va_end(args);
    n = strlen(trouble_text);
    if (n + 1 < sizeof trouble_text) { trouble_text[n] = '\n'; trouble_text[n + 1] = 0; }
}
void k_trouble(Out out) { out_text(out, trouble_text); trouble_text[0] = 0; }

// ── The functions of Vulkan ──────────

#define OF_INSTANCE(F) F(DestroyInstance) F(EnumeratePhysicalDevices) F(GetPhysicalDeviceProperties) F(GetPhysicalDeviceProperties2) F(GetPhysicalDeviceMemoryProperties) \
    F(GetPhysicalDeviceQueueFamilyProperties) F(GetPhysicalDeviceFeatures) F(EnumerateDeviceExtensionProperties) F(CreateDevice) F(GetDeviceProcAddr) F(GetPhysicalDeviceFormatProperties)
#define OF_DEVICE(F) F(DestroyDevice) F(GetDeviceQueue) F(DeviceWaitIdle) F(CreateBuffer) F(DestroyBuffer) F(GetBufferMemoryRequirements) F(AllocateMemory) F(FreeMemory) F(BindBufferMemory) \
    F(MapMemory) F(CreateImage) F(DestroyImage) F(GetImageMemoryRequirements) F(BindImageMemory) F(CreateImageView) F(DestroyImageView) F(CreateSampler) F(DestroySampler) \
    F(CreateDescriptorSetLayout) F(DestroyDescriptorSetLayout) F(CreateDescriptorPool) F(DestroyDescriptorPool) F(AllocateDescriptorSets) F(UpdateDescriptorSets) F(CreatePipelineLayout) \
    F(DestroyPipelineLayout) F(CreateShaderModule) F(DestroyShaderModule) F(CreateComputePipelines) F(CreateGraphicsPipelines) F(DestroyPipeline) F(CreateRenderPass) F(DestroyRenderPass) \
    F(CreateFramebuffer) F(DestroyFramebuffer) F(CreateCommandPool) F(DestroyCommandPool) F(AllocateCommandBuffers) F(BeginCommandBuffer) F(EndCommandBuffer) F(ResetCommandBuffer) \
    F(CmdBindPipeline) F(CmdBindDescriptorSets) F(CmdPushConstants) F(CmdDispatch) F(CmdDispatchIndirect) F(CmdPipelineBarrier) F(CmdFillBuffer) F(CmdBeginRenderPass) F(CmdEndRenderPass) \
    F(CmdDraw) F(CmdSetViewport) F(CmdSetScissor) F(CmdResetQueryPool) F(CmdWriteTimestamp) F(CmdCopyImageToBuffer) F(CreateQueryPool) F(DestroyQueryPool) \
    F(GetQueryPoolResults) F(CreatePipelineCache) F(DestroyPipelineCache) F(GetPipelineCacheData) F(CreateFence) F(DestroyFence) F(WaitForFences) F(ResetFences) F(CreateSemaphore) F(DestroySemaphore) F(QueueSubmit)
#define OF_SCREEN(F) F(CreateSwapchainKHR) F(DestroySwapchainKHR) F(GetSwapchainImagesKHR) F(AcquireNextImageKHR) F(QueuePresentKHR)
#define DECLARE(name) static PFN_vk##name vk##name;
OF_INSTANCE(DECLARE) OF_DEVICE(DECLARE) OF_SCREEN(DECLARE)
DECLARE(GetInstanceProcAddr) DECLARE(CreateInstance) DECLARE(EnumerateInstanceVersion) DECLARE(DestroySurfaceKHR)
DECLARE(GetPhysicalDeviceSurfaceSupportKHR) DECLARE(GetPhysicalDeviceSurfaceCapabilitiesKHR) DECLARE(GetPhysicalDeviceSurfaceFormatsKHR)
DECLARE(GetPastPresentationTimingGOOGLE) DECLARE(GetRefreshCycleDurationGOOGLE)

enum { SLOTS = 3, STAMPS = 64, IMAGES = 8, BUFFERS = 11, CAMERAS = 13, EYES = 64, EYE = 160, PIPES = 48, PUSH = 112 };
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
    size_t kept;                                                   // so many bytes of `cache` are in the file
    bool has_timing;
    VkDescriptorSetLayout set_layout;
    VkPipelineLayout layout;
    VkDescriptorPool pool;
    VkDescriptorSet set;
    VkSampler smooth;
    VkCommandPool commands;
    VkPipelineCache cache;                                         // shaders that the driver has translated already
    VkQueryPool stamps;
    struct { VkCommandBuffer cmd; VkFence done; VkSemaphore ready; uint32_t stamps; bool busy, timed, shown; double start, cpu; } slot[SLOTS];
    int now;                                                       // the slot that is being filled
    double ms[STAMPS];
    uint32_t ms_count;
    struct { VkBuffer buffer; VkDeviceMemory memory; uint8_t *mapped; uint64_t size; } buffers[CAMERAS + 1];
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

// The chip stopped, and Android has started it anew. All that was on it is gone, but this app can open it again without a new start (src/play.goose, docs/18-FAR-ZOOM.md).
static bool lost;
bool k_gpu_lost(void) { return lost; }
static int until_lost, lost_again;                                  // a test: after so many pictures it says so, and then again after so many. Below 0: pieces of work
static bool any_piece;
void k_test_lost(int32_t after, int32_t again) { any_piece = after < 0; until_lost = any_piece ? -after : after; lost_again = again; }
static bool ok(VkResult r, const char *what) {
    if (r == VK_SUCCESS) return true;
    if (r == VK_ERROR_DEVICE_LOST) lost = true;
    trouble("%s: Vulkan says %d", what, (int)r);
    return false;
}

double k_now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec + (double)t.tv_nsec * 1e-9; }
void k_sleep(double s) { struct timespec t = { (time_t)s, (long)((s - (double)(time_t)s) * 1e9) }; nanosleep(&t, NULL); }

// ── Start ──────────

static bool has(const VkExtensionProperties *list, uint32_t n, const char *name) {
    for (uint32_t i = 0; i < n; i++) if (!strcmp(list[i].extensionName, name)) return true;
    return false;
}

static uint32_t memory_kind(uint32_t bits, VkMemoryPropertyFlags want) {
    for (uint32_t i = 0; i < g.memory.memoryTypeCount; i++)
        if ((bits >> i & 1) && (g.memory.memoryTypes[i].propertyFlags & want) == want) return i;
    return UINT32_MAX;
}

// Seconds that one piece of work may take. More: the chip hangs. The driver never comes back then, not even to close it, so nothing of it is touched any more.
static double patience = 20;
static bool stuck;
bool gpu_stuck(void) { return stuck; }
void k_patience(double seconds) { patience = seconds; }
#ifndef __ANDROID__
static int until_stuck;                                             // a test: this piece of work from now on never comes back
void k_test_stuck(int32_t after) { until_stuck = after; }
#endif

bool k_gpu_open(void) {
    step("opening", "Vulkan");
    stuck = lost = false; patience = 20;
#ifdef __ANDROID__
    g.library = dlopen("libvulkan.so", RTLD_NOW | RTLD_LOCAL);
#else
    g.library = dlopen("libvulkan.so.1", RTLD_NOW | RTLD_LOCAL);
#endif
    if (!g.library) { trouble("this device has no Vulkan"); return false; }
    vkGetInstanceProcAddr = (PFN_vkGetInstanceProcAddr)dlsym(g.library, "vkGetInstanceProcAddr");
    vkCreateInstance = (PFN_vkCreateInstance)vkGetInstanceProcAddr(NULL, "vkCreateInstance");
    VkApplicationInfo app = { VK_STRUCTURE_TYPE_APPLICATION_INFO, .pApplicationName = "Kontinuum check", .applicationVersion = 1, .apiVersion = VK_API_VERSION_1_1 };
    const char *of_instance[] = { VK_KHR_SURFACE_EXTENSION_NAME,
#ifdef __ANDROID__
        VK_KHR_ANDROID_SURFACE_EXTENSION_NAME,
#else
        VK_EXT_HEADLESS_SURFACE_EXTENSION_NAME,                    // a window that nobody sees, for the test with three pictures on their way at once
#endif
    };
    VkInstanceCreateInfo info = { VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, .pApplicationInfo = &app,
        .enabledExtensionCount = gpu_window ? sizeof of_instance / sizeof *of_instance : 0, .ppEnabledExtensionNames = of_instance };
    if (!ok(vkCreateInstance(&info, NULL, &g.instance), "starting Vulkan")) return false;
#define LOAD(name) vk##name = (PFN_vk##name)vkGetInstanceProcAddr(g.instance, "vk" #name); if (!vk##name) { trouble("Vulkan lacks %s", #name); return false; }
    OF_INSTANCE(LOAD)
    if (gpu_window) {
        LOAD(DestroySurfaceKHR) LOAD(GetPhysicalDeviceSurfaceSupportKHR) LOAD(GetPhysicalDeviceSurfaceCapabilitiesKHR) LOAD(GetPhysicalDeviceSurfaceFormatsKHR)
    }
    uint32_t n = 4;
    VkPhysicalDevice chips[4];
    if (vkEnumeratePhysicalDevices(g.instance, &n, chips) < 0 || !n) { trouble("no graphics chip with Vulkan"); return false; }
    g.chip = chips[0];
    VkPhysicalDeviceDriverProperties driver = { VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DRIVER_PROPERTIES };
    VkPhysicalDeviceProperties2 all = { VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2, &driver };
    vkGetPhysicalDeviceProperties(g.chip, &g.about);
    if (g.about.apiVersion < VK_API_VERSION_1_1) { trouble("Vulkan 1.1 is needed"); return false; }
    vkGetPhysicalDeviceProperties2(g.chip, &all);
    snprintf(g.driver, sizeof g.driver, "%s %s", driver.driverName, driver.driverInfo);
    for (char *c = g.driver; *c; c++) if (*c == '\n' || *c == '\r') *c = ' ';
    vkGetPhysicalDeviceMemoryProperties(g.chip, &g.memory);

    VkQueueFamilyProperties families[16];
    n = 16;
    vkGetPhysicalDeviceQueueFamilyProperties(g.chip, &n, families);
    g.family = UINT32_MAX;
    for (uint32_t i = 0; i < n && g.family == UINT32_MAX; i++)
        if ((families[i].queueFlags & (VK_QUEUE_GRAPHICS_BIT | VK_QUEUE_COMPUTE_BIT)) == (VK_QUEUE_GRAPHICS_BIT | VK_QUEUE_COMPUTE_BIT)) g.family = i;
    if (g.family == UINT32_MAX) { trouble("no queue for drawing and calculating"); return false; }
    g.stamp_bits = families[g.family].timestampValidBits;
    g.stamp_step = g.about.limits.timestampPeriod;

    step("opening", g.about.deviceName);
    static VkExtensionProperties known[512];
    n = 512;
    vkEnumerateDeviceExtensionProperties(g.chip, NULL, &n, known);
    const char *of_device[2];
    uint32_t used = 0;
    if (gpu_window) {
        of_device[used++] = VK_KHR_SWAPCHAIN_EXTENSION_NAME;
        g.has_timing = has(known, n, VK_GOOGLE_DISPLAY_TIMING_EXTENSION_NAME);
        if (g.has_timing) of_device[used++] = VK_GOOGLE_DISPLAY_TIMING_EXTENSION_NAME;
    }
    float first = 1;
    VkDeviceQueueCreateInfo queue = { VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO, .queueFamilyIndex = g.family, .queueCount = 1, .pQueuePriorities = &first };
    VkDeviceCreateInfo device = { VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO, .queueCreateInfoCount = 1, .pQueueCreateInfos = &queue, .enabledExtensionCount = used, .ppEnabledExtensionNames = of_device };
    if (!ok(vkCreateDevice(g.chip, &device, NULL, &g.device), "opening the graphics chip")) return false;
#define LOAD_D(name) vk##name = (PFN_vk##name)vkGetDeviceProcAddr(g.device, "vk" #name); if (!vk##name) { trouble("Vulkan lacks %s", #name); return false; }
    OF_DEVICE(LOAD_D)
    if (gpu_window) { OF_SCREEN(LOAD_D) }
    if (g.has_timing) { LOAD_D(GetPastPresentationTimingGOOGLE) LOAD_D(GetRefreshCycleDurationGOOGLE) }
    vkGetDeviceQueue(g.device, g.family, 0, &g.queue);

    // One layout for everything.
    VkDescriptorSetLayoutBinding places[BUFFERS + 3];
    uint32_t p = 0;
    VkShaderStageFlags everywhere = VK_SHADER_STAGE_COMPUTE_BIT | VK_SHADER_STAGE_VERTEX_BIT | VK_SHADER_STAGE_FRAGMENT_BIT;
    for (uint32_t i = 0; i < BUFFERS; i++) places[p++] = (VkDescriptorSetLayoutBinding){ i, VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 1, VK_SHADER_STAGE_COMPUTE_BIT, NULL };
    places[p++] = (VkDescriptorSetLayoutBinding){ AT_PICTURE_WRITE, VK_DESCRIPTOR_TYPE_STORAGE_IMAGE, 1, VK_SHADER_STAGE_COMPUTE_BIT, NULL };
    places[p++] = (VkDescriptorSetLayoutBinding){ AT_PICTURE_READ, VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER, 1, VK_SHADER_STAGE_FRAGMENT_BIT, NULL };
    places[p++] = (VkDescriptorSetLayoutBinding){ CAMERAS, VK_DESCRIPTOR_TYPE_UNIFORM_BUFFER, 1, everywhere, NULL };
    VkDescriptorSetLayoutCreateInfo set = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO, .bindingCount = p, .pBindings = places };
    if (!ok(vkCreateDescriptorSetLayout(g.device, &set, NULL, &g.set_layout), "layout")) return false;
    VkPushConstantRange push = { everywhere, 0, PUSH };
    VkPipelineLayoutCreateInfo layout = { VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO, .setLayoutCount = 1, .pSetLayouts = &g.set_layout, .pushConstantRangeCount = 1, .pPushConstantRanges = &push };
    if (!ok(vkCreatePipelineLayout(g.device, &layout, NULL, &g.layout), "layout")) return false;
    VkDescriptorPoolSize sizes[] = { { VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, BUFFERS }, { VK_DESCRIPTOR_TYPE_STORAGE_IMAGE, 1 }, { VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER, 1 }, { VK_DESCRIPTOR_TYPE_UNIFORM_BUFFER, 1 } };
    VkDescriptorPoolCreateInfo pool = { VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO, .maxSets = 1, .poolSizeCount = 4, .pPoolSizes = sizes };
    if (!ok(vkCreateDescriptorPool(g.device, &pool, NULL, &g.pool), "descriptors")) return false;
    VkDescriptorSetAllocateInfo one = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO, .descriptorPool = g.pool, .descriptorSetCount = 1, .pSetLayouts = &g.set_layout };
    if (!ok(vkAllocateDescriptorSets(g.device, &one, &g.set), "descriptors")) return false;
    VkSamplerCreateInfo sampler = { VK_STRUCTURE_TYPE_SAMPLER_CREATE_INFO, .magFilter = VK_FILTER_LINEAR, .minFilter = VK_FILTER_LINEAR,
        .addressModeU = VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_EDGE, .addressModeV = VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_EDGE, .addressModeW = VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_EDGE };
    if (!ok(vkCreateSampler(g.device, &sampler, NULL, &g.smooth), "sampler")) return false;

    VkCommandPoolCreateInfo commands = { VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO, .flags = VK_COMMAND_POOL_CREATE_RESET_COMMAND_BUFFER_BIT, .queueFamilyIndex = g.family };
    if (!ok(vkCreateCommandPool(g.device, &commands, NULL, &g.commands), "commands")) return false;
    VkQueryPoolCreateInfo stamps = { VK_STRUCTURE_TYPE_QUERY_POOL_CREATE_INFO, .queryType = VK_QUERY_TYPE_TIMESTAMP, .queryCount = SLOTS * STAMPS };
    if (!ok(vkCreateQueryPool(g.device, &stamps, NULL, &g.stamps), "clock of the graphics chip")) return false;
    for (int i = 0; i < SLOTS; i++) {
        VkCommandBufferAllocateInfo cmd = { VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO, .commandPool = g.commands, .level = VK_COMMAND_BUFFER_LEVEL_PRIMARY, .commandBufferCount = 1 };
        VkFenceCreateInfo fence = { VK_STRUCTURE_TYPE_FENCE_CREATE_INFO };
        VkSemaphoreCreateInfo semaphore = { VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO };
        if (!ok(vkAllocateCommandBuffers(g.device, &cmd, &g.slot[i].cmd), "commands") || !ok(vkCreateFence(g.device, &fence, NULL, &g.slot[i].done), "fence") ||
            !ok(vkCreateSemaphore(g.device, &semaphore, NULL, &g.slot[i].ready), "semaphore")) return false;
    }

    // Translating the shaders takes the driver a moment. What it made the last time is in a file, and the driver itself looks if that still fits.
    void *old = NULL;
    size_t many = 0;
    FILE *file = gpu_kept[0] ? fopen(gpu_kept, "rb") : NULL;
    if (file) {
        fseek(file, 0, SEEK_END);
        long n = ftell(file);
        rewind(file);
        if (n > 32 && n < 64 << 20 && (old = malloc((size_t)n)) && fread(old, 1, (size_t)n, file) == (size_t)n) many = (size_t)n;
        fclose(file);
    }
    // The driver only takes what it made itself. After an update of the phone the old file is of no use: then it counts as no file, and a new one is written.
    struct { uint32_t size, version, vendor, device; uint8_t id[VK_UUID_SIZE]; } head;
    if (many >= sizeof head) {
        memcpy(&head, old, sizeof head);
        if (head.vendor != g.about.vendorID || head.device != g.about.deviceID || memcmp(head.id, g.about.pipelineCacheUUID, VK_UUID_SIZE)) many = 0;
    }
    VkPipelineCacheCreateInfo cache = { VK_STRUCTURE_TYPE_PIPELINE_CACHE_CREATE_INFO, .initialDataSize = many, .pInitialData = many ? old : NULL };
    if (vkCreatePipelineCache(g.device, &cache, NULL, &g.cache) != VK_SUCCESS) g.cache = VK_NULL_HANDLE;           // it goes without, too
    free(old);
    g.kept = many;
    return true;
}
void k_gpu_remember(void) {                                        // after the shaders are ready: for the next start
    size_t n = 0;
    if (!gpu_kept[0] || !g.cache || vkGetPipelineCacheData(g.device, g.cache, &n, NULL) != VK_SUCCESS || n <= g.kept) return;
    uint8_t *data = malloc(n);
    if (data && vkGetPipelineCacheData(g.device, g.cache, &n, data) == VK_SUCCESS) k_file_write((Bytes){ (uint8_t *)gpu_kept, (int64_t)strlen(gpu_kept) }, (Bytes){ data, (int64_t)n });
    free(data);
    g.kept = n;
}

void k_gpu_about(Out out) {
    char line[1024];
    snprintf(line, sizeof line, "%s, Vulkan %u.%u.%u, driver %s", g.about.deviceName, VK_API_VERSION_MAJOR(g.about.apiVersion), VK_API_VERSION_MINOR(g.about.apiVersion),
             VK_API_VERSION_PATCH(g.about.apiVersion), g.driver);
    out_text(out, line);
}
bool k_gpu_software(void) { return g.about.deviceType == VK_PHYSICAL_DEVICE_TYPE_CPU; }
bool k_gpu_clock(void) { return g.stamp_bits != 0 && g.stamp_step > 0; }

// ── Memory and pictures ──────────

bool k_buffer(int32_t at, int64_t bytes, bool shared) {              // shared: the processor reads and writes it, too
    VkBufferUsageFlags use = at == CAMERAS ? VK_BUFFER_USAGE_UNIFORM_BUFFER_BIT : VK_BUFFER_USAGE_STORAGE_BUFFER_BIT | VK_BUFFER_USAGE_TRANSFER_DST_BIT | VK_BUFFER_USAGE_INDIRECT_BUFFER_BIT;
    VkBufferCreateInfo info = { VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO, .size = (VkDeviceSize)bytes, .usage = use };
    if (at != CAMERAS && (uint64_t)bytes > g.about.limits.maxStorageBufferRange) { trouble("one memory may have %u bytes at most", g.about.limits.maxStorageBufferRange); return false; }
    if (!ok(vkCreateBuffer(g.device, &info, NULL, &g.buffers[at].buffer), "memory")) return false;
    VkMemoryRequirements need;
    vkGetBufferMemoryRequirements(g.device, g.buffers[at].buffer, &need);
    VkMemoryPropertyFlags here = VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT | VK_MEMORY_PROPERTY_HOST_COHERENT_BIT;
    uint32_t kind = memory_kind(need.memoryTypeBits, shared ? here | VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT : VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT);
    if (kind == UINT32_MAX) kind = memory_kind(need.memoryTypeBits, shared ? here : 0);
    VkMemoryAllocateInfo take = { VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO, .allocationSize = need.size, .memoryTypeIndex = kind };
    if (kind == UINT32_MAX || !ok(vkAllocateMemory(g.device, &take, NULL, &g.buffers[at].memory), "memory")) return false;
    if (!ok(vkBindBufferMemory(g.device, g.buffers[at].buffer, g.buffers[at].memory, 0), "memory")) return false;
    g.buffers[at].size = (uint64_t)bytes;
    if (shared) {
        if (!ok(vkMapMemory(g.device, g.buffers[at].memory, 0, VK_WHOLE_SIZE, 0, (void **)&g.buffers[at].mapped), "memory")) return false;
        memset(g.buffers[at].mapped, 0, (size_t)bytes);
    }
    return true;
}
void k_write(int32_t at, int64_t offset, Bytes from) {
    if (g.buffers[at].mapped && offset >= 0 && (uint64_t)(offset + from.len) <= g.buffers[at].size) memcpy(g.buffers[at].mapped + offset, from.data, (size_t)from.len);
}
uint32_t k_word(int32_t at, int64_t index) {
    uint32_t w = 0;
    if (g.buffers[at].mapped && index >= 0 && (uint64_t)index * 4 + 4 <= g.buffers[at].size) memcpy(&w, g.buffers[at].mapped + index * 4, 4);
    return w;
}
void k_camera(int32_t i, const void *c) { k_write(CAMERAS, (int64_t)(i & (EYES - 1)) * EYE, (Bytes){ (uint8_t *)c, EYE }); }
void k_set_word(int32_t at, int64_t index, uint32_t w) { k_write(at, index * 4, (Bytes){ (uint8_t *)&w, 4 }); }

static bool make_image(struct Image *to, VkFormat format, uint32_t w, uint32_t h, VkImageUsageFlags use) {
    VkImageCreateInfo info = { VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO, .imageType = VK_IMAGE_TYPE_2D, .format = format, .extent = { w, h, 1 }, .mipLevels = 1, .arrayLayers = 1,
                               .samples = VK_SAMPLE_COUNT_1_BIT, .tiling = VK_IMAGE_TILING_OPTIMAL, .usage = use };
    if (!ok(vkCreateImage(g.device, &info, NULL, &to->image), "picture")) return false;
    VkMemoryRequirements need;
    vkGetImageMemoryRequirements(g.device, to->image, &need);
    uint32_t kind = memory_kind(need.memoryTypeBits, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT);
    if (kind == UINT32_MAX) kind = memory_kind(need.memoryTypeBits, 0);
    VkMemoryAllocateInfo take = { VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO, .allocationSize = need.size, .memoryTypeIndex = kind };
    if (!ok(vkAllocateMemory(g.device, &take, NULL, &to->memory), "memory for a picture") || !ok(vkBindImageMemory(g.device, to->image, to->memory, 0), "picture")) return false;
    VkImageViewCreateInfo view = { VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO, .image = to->image, .viewType = VK_IMAGE_VIEW_TYPE_2D, .format = format,
        .subresourceRange = { VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1 } };
    return ok(vkCreateImageView(g.device, &view, NULL, &to->view), "picture");
}

static VkRenderPass make_pass(VkFormat colour, VkImageLayout after) {
    VkAttachmentDescription part = { 0, colour, VK_SAMPLE_COUNT_1_BIT, VK_ATTACHMENT_LOAD_OP_DONT_CARE, VK_ATTACHMENT_STORE_OP_STORE,
        VK_ATTACHMENT_LOAD_OP_DONT_CARE, VK_ATTACHMENT_STORE_OP_DONT_CARE, VK_IMAGE_LAYOUT_UNDEFINED, after };
    VkAttachmentReference c = { 0, VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL };
    VkSubpassDescription sub = { .pipelineBindPoint = VK_PIPELINE_BIND_POINT_GRAPHICS, .colorAttachmentCount = 1, .pColorAttachments = &c };
    VkPipelineStageFlags out = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT;
    VkSubpassDependency order[2] = { { VK_SUBPASS_EXTERNAL, 0, out, out, VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT, VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT, 0 },
        { 0, VK_SUBPASS_EXTERNAL, out, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT | VK_PIPELINE_STAGE_TRANSFER_BIT, VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT, VK_ACCESS_SHADER_READ_BIT | VK_ACCESS_TRANSFER_READ_BIT, 0 } };
    VkRenderPassCreateInfo info = { VK_STRUCTURE_TYPE_RENDER_PASS_CREATE_INFO, .attachmentCount = 1, .pAttachments = &part, .subpassCount = 1, .pSubpasses = &sub, .dependencyCount = 2, .pDependencies = order };
    VkRenderPass pass = VK_NULL_HANDLE;
    ok(vkCreateRenderPass(g.device, &info, NULL, &pass), "render pass");
    return pass;
}
static VkFramebuffer make_frame(VkRenderPass pass, VkImageView view, uint32_t w, uint32_t h) {
    VkFramebufferCreateInfo info = { VK_STRUCTURE_TYPE_FRAMEBUFFER_CREATE_INFO, .renderPass = pass, .attachmentCount = 1, .pAttachments = &view, .width = w, .height = h, .layers = 1 };
    VkFramebuffer frame = VK_NULL_HANDLE;
    ok(vkCreateFramebuffer(g.device, &info, NULL, &frame), "framebuffer");
    return frame;
}

static VkShaderModule module_of(const char *name) {
    for (size_t i = 0; i < sizeof SHADERS / sizeof *SHADERS; i++) if (!strcmp(SHADERS[i].name, name)) {
        VkShaderModuleCreateInfo info = { VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO, .codeSize = SHADERS[i].size, .pCode = SHADERS[i].code };
        VkShaderModule made = VK_NULL_HANDLE;
        ok(vkCreateShaderModule(g.device, &info, NULL, &made), name);
        return made;
    }
    trouble("no shader %s", name);
    return VK_NULL_HANDLE;
}

static VkPipeline make_drawing(const char *vert, const char *frag, VkRenderPass pass) {
    step("shader", frag);
    VkShaderModule v = module_of(vert), f = module_of(frag);
    if (!v || !f) return VK_NULL_HANDLE;
    VkPipelineShaderStageCreateInfo stages[2] = {
        { VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_VERTEX_BIT, .module = v, .pName = "main" },
        { VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_FRAGMENT_BIT, .module = f, .pName = "main" } };
    VkPipelineVertexInputStateCreateInfo input = { VK_STRUCTURE_TYPE_PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO };
    VkPipelineInputAssemblyStateCreateInfo shape = { VK_STRUCTURE_TYPE_PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO, .topology = VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST };
    VkPipelineViewportStateCreateInfo viewport = { VK_STRUCTURE_TYPE_PIPELINE_VIEWPORT_STATE_CREATE_INFO, .viewportCount = 1, .scissorCount = 1 };
    VkPipelineRasterizationStateCreateInfo raster = { VK_STRUCTURE_TYPE_PIPELINE_RASTERIZATION_STATE_CREATE_INFO, .polygonMode = VK_POLYGON_MODE_FILL,
        .cullMode = VK_CULL_MODE_NONE, .lineWidth = 1 };
    VkPipelineMultisampleStateCreateInfo samples = { VK_STRUCTURE_TYPE_PIPELINE_MULTISAMPLE_STATE_CREATE_INFO, .rasterizationSamples = VK_SAMPLE_COUNT_1_BIT };
    VkPipelineColorBlendAttachmentState blend = { .colorWriteMask = 15 };
    VkPipelineColorBlendStateCreateInfo colour = { VK_STRUCTURE_TYPE_PIPELINE_COLOR_BLEND_STATE_CREATE_INFO, .attachmentCount = 1, .pAttachments = &blend };
    VkDynamicState loose[2] = { VK_DYNAMIC_STATE_VIEWPORT, VK_DYNAMIC_STATE_SCISSOR };
    VkPipelineDynamicStateCreateInfo dynamic = { VK_STRUCTURE_TYPE_PIPELINE_DYNAMIC_STATE_CREATE_INFO, .dynamicStateCount = 2, .pDynamicStates = loose };
    VkGraphicsPipelineCreateInfo info = { VK_STRUCTURE_TYPE_GRAPHICS_PIPELINE_CREATE_INFO, .stageCount = 2, .pStages = stages, .pVertexInputState = &input, .pInputAssemblyState = &shape,
        .pViewportState = &viewport, .pRasterizationState = &raster, .pMultisampleState = &samples, .pColorBlendState = &colour, .pDynamicState = &dynamic,
        .layout = g.layout, .renderPass = pass };
    VkPipeline pipe = VK_NULL_HANDLE;
    ok(vkCreateGraphicsPipelines(g.device, g.cache, 1, &info, NULL, &pipe), frag);
    vkDestroyShaderModule(g.device, v, NULL);
    vkDestroyShaderModule(g.device, f, NULL);
    return pipe;
}

enum { PIPE_LAST = PIPES - 3, PIPE_SCREEN, PIPE_PATTERN };

// The pictures of the size that is worked out, and of the size it is enlarged to. All memory must exist before.
bool k_pictures(int32_t width, int32_t height, int32_t last_width, int32_t last_height) {
    step("making", "pictures");
    g.width = (uint32_t)width; g.height = (uint32_t)height; g.last_width = (uint32_t)last_width; g.last_height = (uint32_t)last_height;
    if (!make_image(&g.picture, VK_FORMAT_R8G8B8A8_UNORM, g.width, g.height, VK_IMAGE_USAGE_STORAGE_BIT | VK_IMAGE_USAGE_SAMPLED_BIT | VK_IMAGE_USAGE_TRANSFER_SRC_BIT) ||
        !make_image(&g.last, VK_FORMAT_R8G8B8A8_UNORM, g.last_width, g.last_height, VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT | VK_IMAGE_USAGE_TRANSFER_SRC_BIT)) return false;
    g.last_pass = make_pass(VK_FORMAT_R8G8B8A8_UNORM, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL);
    g.last_frame = make_frame(g.last_pass, g.last.view, g.last_width, g.last_height);
    g.pipes[PIPE_LAST].pipe = make_drawing("full.vert", "final.frag", g.last_pass);
    if (!g.last_frame || !g.pipes[PIPE_LAST].pipe) return false;

    VkDescriptorBufferInfo b[CAMERAS + 1];
    VkWriteDescriptorSet w[BUFFERS + 3];
    uint32_t n = 0;
    for (uint32_t i = 0; i <= CAMERAS; i++) {
        if (!g.buffers[i].buffer) continue;
        b[i] = (VkDescriptorBufferInfo){ g.buffers[i].buffer, 0, VK_WHOLE_SIZE };
        w[n++] = (VkWriteDescriptorSet){ VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = g.set, .dstBinding = i, .descriptorCount = 1,
            .descriptorType = i == CAMERAS ? VK_DESCRIPTOR_TYPE_UNIFORM_BUFFER : VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, .pBufferInfo = &b[i] };
    }
    VkDescriptorImageInfo images[2] = { { VK_NULL_HANDLE, g.picture.view, VK_IMAGE_LAYOUT_GENERAL }, { g.smooth, g.picture.view, VK_IMAGE_LAYOUT_GENERAL } };
    for (uint32_t i = 0; i < 2; i++)
        w[n++] = (VkWriteDescriptorSet){ VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = g.set, .dstBinding = i ? AT_PICTURE_READ : AT_PICTURE_WRITE, .descriptorCount = 1,
            .descriptorType = i ? VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER : VK_DESCRIPTOR_TYPE_STORAGE_IMAGE, .pImageInfo = &images[i] };
    vkUpdateDescriptorSets(g.device, n, w, 0, NULL);
    return true;
}

int32_t k_pipe(Bytes name) {
    char text[24];
    int n = (int)(name.len < 23 ? name.len : 23);
    memcpy(text, name.data, (size_t)n);
    text[n] = 0;
    int i = 0;
    while (i < PIPE_LAST && g.pipes[i].name[0] && strcmp(g.pipes[i].name, text)) i++;
    if (i == PIPE_LAST) { trouble("too many shaders"); return -1; }
    if (g.pipes[i].name[0]) return i;
    step("shader", text);
    VkShaderModule code = module_of(text);
    if (!code) return -1;
    VkComputePipelineCreateInfo info = { VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO, .layout = g.layout,
        .stage = { VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_COMPUTE_BIT, .module = code, .pName = "main" } };
    double begun = k_now();
    bool fine = ok(vkCreateComputePipelines(g.device, g.cache, 1, &info, NULL, &g.pipes[i].pipe), text);
    vkDestroyShaderModule(g.device, code, NULL);
    if (fine && k_now() - begun > 0.5) k_gpu_remember();           // it took long: keep it at once, so that it is not lost when somebody closes the app now
    if (!fine) return -1;
    strcpy(g.pipes[i].name, text);
    return i;
}

// ── Work ──────────

static void collect(int i) {                                       // reads the clock of a slot whose work is done
    uint64_t t[STAMPS];
    uint32_t n = g.slot[i].stamps;
    if (g.slot[i].timed || n < 2 || !k_gpu_clock()) return;
    if (vkGetQueryPoolResults(g.device, g.stamps, (uint32_t)i * STAMPS, n, sizeof t, t, 8, VK_QUERY_RESULT_64_BIT | VK_QUERY_RESULT_WAIT_BIT) != VK_SUCCESS) return;
    uint64_t mask = g.stamp_bits >= 64 ? ~0ull : (1ull << g.stamp_bits) - 1;
    g.ms_count = n - 1;
    for (uint32_t k = 0; k + 1 < n; k++) g.ms[k] = (double)((t[k + 1] - t[k]) & mask) * g.stamp_step * 1e-6;
    g.slot[i].timed = true;
}
static bool finish(int i) {
    if (!g.slot[i].busy) return true;
    VkResult r = vkWaitForFences(g.device, 1, &g.slot[i].done, VK_TRUE, (uint64_t)((k_gpu_software() ? 120 : patience) * 1e9));         // a chip made of software translates its shaders only now
#ifndef __ANDROID__
    if (until_stuck && --until_stuck == 0) r = VK_TIMEOUT;
#endif
    if ((g.slot[i].shown || any_piece) && until_lost && --until_lost == 0) { r = VK_ERROR_DEVICE_LOST; until_lost = lost_again; }
    if (r == VK_ERROR_DEVICE_LOST) return ok(r, "waiting for the graphics chip");
    if (r != VK_SUCCESS) { stuck = true; trouble("the graphics chip did not finish its work: Vulkan says %d", (int)r); return false; }
    vkResetFences(g.device, 1, &g.slot[i].done);
    g.slot[i].busy = false;
    collect(i);
    if (g.slot[i].shown) {                                         // a picture for the screen is finished: tell Android how long it took
        double sum = 0;
        for (uint32_t k = 0; k < g.ms_count; k++) sum += g.ms[k];
        if (g.slot[i].timed) hurry_told(g.slot[i].start, g.slot[i].cpu, sum * 0.001);
        g.slot[i].shown = false;
    }
    return true;
}

bool k_begin(void) {
    g.now = (g.now + 1) % SLOTS;
    if (!finish(g.now)) return false;
    VkCommandBuffer cmd = g.slot[g.now].cmd;
    VkCommandBufferBeginInfo info = { VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO, .flags = VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT };
    if (!ok(vkBeginCommandBuffer(cmd, &info), "commands")) return false;
    if (g.stamp_bits) vkCmdResetQueryPool(cmd, g.stamps, (uint32_t)g.now * STAMPS, STAMPS);
    g.slot[g.now].stamps = 0;
    g.slot[g.now].timed = false;
    vkCmdBindDescriptorSets(cmd, VK_PIPELINE_BIND_POINT_COMPUTE, g.layout, 0, 1, &g.set, 0, NULL);
    vkCmdBindDescriptorSets(cmd, VK_PIPELINE_BIND_POINT_GRAPHICS, g.layout, 0, 1, &g.set, 0, NULL);
    // The last picture may still be on its way to the screen, enlarged from the same memory: nothing new is written there before that is done. Up to 0.2.1 nothing said so.
    vkCmdPipelineBarrier(cmd, VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, 0, 0, NULL, 0, NULL, 0, NULL);
    return true;
}
void k_stamp(void) {
    if (!g.stamp_bits || g.slot[g.now].stamps == STAMPS) return;
    vkCmdWriteTimestamp(g.slot[g.now].cmd, VK_PIPELINE_STAGE_BOTTOM_OF_PIPE_BIT, g.stamps, (uint32_t)g.now * STAMPS + g.slot[g.now].stamps++);
}
static void prepare(int32_t pipe, const void *push, VkPipelineBindPoint how) {
    VkCommandBuffer cmd = g.slot[g.now].cmd;
    vkCmdBindPipeline(cmd, how, g.pipes[pipe].pipe);
    vkCmdPushConstants(cmd, g.layout, VK_SHADER_STAGE_COMPUTE_BIT | VK_SHADER_STAGE_VERTEX_BIT | VK_SHADER_STAGE_FRAGMENT_BIT, 0, PUSH, push);
}
void k_run(int32_t pipe, const void *push, int32_t x, int32_t y) {
    if (pipe < 0) return;
    prepare(pipe, push, VK_PIPELINE_BIND_POINT_COMPUTE);
    vkCmdDispatch(g.slot[g.now].cmd, (uint32_t)x, (uint32_t)y, 1);
}
void k_run_counted(int32_t pipe, const void *push, int32_t buffer, int64_t offset) {   // how many groups stands in a buffer
    if (pipe < 0) return;
    prepare(pipe, push, VK_PIPELINE_BIND_POINT_COMPUTE);
    vkCmdDispatchIndirect(g.slot[g.now].cmd, g.buffers[buffer].buffer, (VkDeviceSize)offset);
}
void k_then(void) {                                                // everything before this is finished before everything after it begins
    VkMemoryBarrier b = { VK_STRUCTURE_TYPE_MEMORY_BARRIER, .srcAccessMask = VK_ACCESS_SHADER_WRITE_BIT | VK_ACCESS_TRANSFER_WRITE_BIT,
        .dstAccessMask = VK_ACCESS_SHADER_READ_BIT | VK_ACCESS_SHADER_WRITE_BIT | VK_ACCESS_INDIRECT_COMMAND_READ_BIT | VK_ACCESS_TRANSFER_WRITE_BIT };
    vkCmdPipelineBarrier(g.slot[g.now].cmd, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT | VK_PIPELINE_STAGE_TRANSFER_BIT, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT | VK_PIPELINE_STAGE_DRAW_INDIRECT_BIT |
        VK_PIPELINE_STAGE_VERTEX_SHADER_BIT | VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT | VK_PIPELINE_STAGE_TRANSFER_BIT, 0, 1, &b, 0, NULL, 0, NULL);
}
void k_fill(int32_t buffer, uint32_t value, int64_t words) {        // 0 words: all of it
    vkCmdFillBuffer(g.slot[g.now].cmd, g.buffers[buffer].buffer, 0, words ? (VkDeviceSize)words * 4 : VK_WHOLE_SIZE, value);
}
void k_open_picture(void) {                                        // once, before the first picture is written
    VkImageMemoryBarrier b = { VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER, .dstAccessMask = VK_ACCESS_SHADER_WRITE_BIT | VK_ACCESS_SHADER_READ_BIT, .oldLayout = VK_IMAGE_LAYOUT_UNDEFINED,
        .newLayout = VK_IMAGE_LAYOUT_GENERAL, .srcQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED, .dstQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED, .image = g.picture.image, .subresourceRange = { VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1 } };
    vkCmdPipelineBarrier(g.slot[g.now].cmd, VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT | VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT, 0, 0, NULL, 0, NULL, 1, &b);
}

static void draw(VkRenderPass pass, VkFramebuffer frame, uint32_t w, uint32_t h, int32_t pipe, const void *push) {
    VkCommandBuffer cmd = g.slot[g.now].cmd;
    VkRenderPassBeginInfo info = { VK_STRUCTURE_TYPE_RENDER_PASS_BEGIN_INFO, .renderPass = pass, .framebuffer = frame, .renderArea = { { 0, 0 }, { w, h } } };
    vkCmdBeginRenderPass(cmd, &info, VK_SUBPASS_CONTENTS_INLINE);
    VkViewport view = { 0, 0, (float)w, (float)h, 0, 1 };
    VkRect2D all = { { 0, 0 }, { w, h } };
    vkCmdSetViewport(cmd, 0, 1, &view);
    vkCmdSetScissor(cmd, 0, 1, &all);
    prepare(pipe, push, VK_PIPELINE_BIND_POINT_GRAPHICS);
    vkCmdDraw(cmd, 3, 1, 0, 0);
    vkCmdEndRenderPass(cmd);
}
void k_draw_last(const void *push) { draw(g.last_pass, g.last_frame, g.last_width, g.last_height, PIPE_LAST, push); }

static bool send(VkSemaphore wait, VkSemaphore signal) {
    VkCommandBuffer cmd = g.slot[g.now].cmd;
    if (!ok(vkEndCommandBuffer(cmd), "commands")) return false;
    VkPipelineStageFlags at = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT;
    VkSubmitInfo info = { VK_STRUCTURE_TYPE_SUBMIT_INFO, .waitSemaphoreCount = wait ? 1 : 0, .pWaitSemaphores = &wait, .pWaitDstStageMask = &at, .commandBufferCount = 1, .pCommandBuffers = &cmd,
        .signalSemaphoreCount = signal ? 1 : 0, .pSignalSemaphores = &signal };
    if (!ok(vkQueueSubmit(g.queue, 1, &info, g.slot[g.now].done), "giving work to the graphics chip")) return false;
    g.slot[g.now].busy = true;
    return true;
}
bool k_end(void) {                                                 // does the work and waits for it
    VkMemoryBarrier b = { VK_STRUCTURE_TYPE_MEMORY_BARRIER, .srcAccessMask = VK_ACCESS_SHADER_WRITE_BIT | VK_ACCESS_TRANSFER_WRITE_BIT, .dstAccessMask = VK_ACCESS_HOST_READ_BIT };
    vkCmdPipelineBarrier(g.slot[g.now].cmd, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT | VK_PIPELINE_STAGE_TRANSFER_BIT, VK_PIPELINE_STAGE_HOST_BIT, 0, 1, &b, 0, NULL, 0, NULL);
    return send(VK_NULL_HANDLE, VK_NULL_HANDLE) && finish(g.now);
}
double k_ms(int32_t i) { return i >= 0 && (uint32_t)i < g.ms_count ? g.ms[i] : 0; }      // from stamp i to stamp i + 1, of the newest finished work

// The worked out picture (or the enlarged one) as bytes, for tests. `to` is a shared buffer and large enough.
void k_copy_picture(bool last, int32_t to) {
    VkBufferImageCopy part = { .imageSubresource = { VK_IMAGE_ASPECT_COLOR_BIT, 0, 0, 1 }, .imageExtent = { last ? g.last_width : g.width, last ? g.last_height : g.height, 1 } };
    VkMemoryBarrier b = { VK_STRUCTURE_TYPE_MEMORY_BARRIER, .srcAccessMask = VK_ACCESS_SHADER_WRITE_BIT, .dstAccessMask = VK_ACCESS_TRANSFER_READ_BIT };
    vkCmdPipelineBarrier(g.slot[g.now].cmd, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, VK_PIPELINE_STAGE_TRANSFER_BIT, 0, 1, &b, 0, NULL, 0, NULL);
    vkCmdCopyImageToBuffer(g.slot[g.now].cmd, last ? g.last.image : g.picture.image, last ? VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL : VK_IMAGE_LAYOUT_GENERAL, g.buffers[to].buffer, 1, &part);
}
void k_save(int32_t from, int64_t bytes, Bytes path) {
    char name[512];
    snprintf(name, sizeof name, "%.*s", (int)path.len, (const char *)path.data);
    FILE *f = fopen(name, "wb");
    if (!f) return;
    fwrite(g.buffers[from].mapped, 1, (size_t)bytes, f);
    fclose(f);
}

// ── The screen ──────────

int32_t k_screen_width(void) { return (int32_t)g.screen_width; }
int32_t k_screen_height(void) { return (int32_t)g.screen_height; }
bool k_screen_clock(void) { return g.has_timing; }
double k_screen_says(void) { return g.refresh ? 1e9 / (double)g.refresh : 0; }

bool k_screen_open(void) {
#ifdef __ANDROID__
    step("opening", "the window");
    if (!gpu_window) { trouble("no window"); return false; }
    PFN_vkCreateAndroidSurfaceKHR create = (PFN_vkCreateAndroidSurfaceKHR)vkGetInstanceProcAddr(g.instance, "vkCreateAndroidSurfaceKHR");
    VkAndroidSurfaceCreateInfoKHR info = { VK_STRUCTURE_TYPE_ANDROID_SURFACE_CREATE_INFO_KHR, .window = gpu_window };
    if (!create || !ok(create(g.instance, &info, NULL, &g.surface), "the window")) return false;
#else
    if (!gpu_window) { trouble("no window here"); return false; }
    PFN_vkCreateHeadlessSurfaceEXT create = (PFN_vkCreateHeadlessSurfaceEXT)vkGetInstanceProcAddr(g.instance, "vkCreateHeadlessSurfaceEXT");
    VkHeadlessSurfaceCreateInfoEXT info = { VK_STRUCTURE_TYPE_HEADLESS_SURFACE_CREATE_INFO_EXT };
    if (!create || !ok(create(g.instance, &info, NULL, &g.surface), "the window")) return false;
#endif
    VkBool32 can = VK_FALSE;
    vkGetPhysicalDeviceSurfaceSupportKHR(g.chip, g.family, g.surface, &can);
    if (!can) { trouble("this chip cannot show pictures in the window"); return false; }
    VkSurfaceCapabilitiesKHR caps;
    if (!ok(vkGetPhysicalDeviceSurfaceCapabilitiesKHR(g.chip, g.surface, &caps), "the window")) return false;
    VkSurfaceFormatKHR formats[64];
    uint32_t n = 64;
    vkGetPhysicalDeviceSurfaceFormatsKHR(g.chip, g.surface, &n, formats);
    VkSurfaceFormatKHR format = formats[0];
    for (uint32_t i = 0; i < n; i++) if (formats[i].format == VK_FORMAT_R8G8B8A8_UNORM && formats[i].colorSpace == VK_COLOR_SPACE_SRGB_NONLINEAR_KHR) format = formats[i];
    g.screen_format = format.format;
    if (caps.currentExtent.width == UINT32_MAX) caps.currentExtent = (VkExtent2D){ 240, 520 };       // that one has no size of its own
    g.screen_width = caps.currentExtent.width;
    g.screen_height = caps.currentExtent.height;
    uint32_t want = caps.minImageCount > 3 ? caps.minImageCount : 3;
    if (caps.maxImageCount && want > caps.maxImageCount) want = caps.maxImageCount;
    VkCompositeAlphaFlagBitsKHR alpha = caps.supportedCompositeAlpha & VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR ? VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR : VK_COMPOSITE_ALPHA_INHERIT_BIT_KHR;
    VkSwapchainCreateInfoKHR chain = { VK_STRUCTURE_TYPE_SWAPCHAIN_CREATE_INFO_KHR, .surface = g.surface, .minImageCount = want, .imageFormat = format.format, .imageColorSpace = format.colorSpace,
        .imageExtent = caps.currentExtent, .imageArrayLayers = 1, .imageUsage = VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT, .preTransform = caps.currentTransform, .compositeAlpha = alpha,
        .presentMode = VK_PRESENT_MODE_FIFO_KHR, .clipped = VK_TRUE };
    if (!ok(vkCreateSwapchainKHR(g.device, &chain, NULL, &g.chain), "the pictures of the window")) return false;
    g.image_count = IMAGES;
    if (vkGetSwapchainImagesKHR(g.device, g.chain, &g.image_count, g.images) != VK_SUCCESS) { trouble("too many pictures in the window"); return false; }
    g.screen_pass = make_pass(g.screen_format, VK_IMAGE_LAYOUT_PRESENT_SRC_KHR);
    for (uint32_t i = 0; i < g.image_count; i++) {
        VkImageViewCreateInfo view = { VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO, .image = g.images[i], .viewType = VK_IMAGE_VIEW_TYPE_2D, .format = g.screen_format,
            .subresourceRange = { VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1 } };
        VkSemaphoreCreateInfo semaphore = { VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO };
        if (!ok(vkCreateImageView(g.device, &view, NULL, &g.views[i]), "picture") || !ok(vkCreateSemaphore(g.device, &semaphore, NULL, &g.finished[i]), "semaphore")) return false;
        g.frames[i] = make_frame(g.screen_pass, g.views[i], g.screen_width, g.screen_height);
    }
    g.pipes[PIPE_SCREEN].pipe = make_drawing("full.vert", "final.frag", g.screen_pass);
    g.pipes[PIPE_PATTERN].pipe = make_drawing("full.vert", "pattern.frag", g.screen_pass);
    if (g.has_timing) {
        VkRefreshCycleDurationGOOGLE r = { 0 };
        if (vkGetRefreshCycleDurationGOOGLE(g.device, g.chain, &r) == VK_SUCCESS) g.refresh = r.refreshDuration;
    }
    return g.pipes[PIPE_SCREEN].pipe && g.pipes[PIPE_PATTERN].pipe;
}

// Everything before k_show may use k_run. The picture is on its way when k_show returns, not on the screen yet.
bool k_frame(void) {
    if (!k_begin()) return false;
    VkResult r = vkAcquireNextImageKHR(g.device, g.chain, 5000000000ull, g.slot[g.now].ready, VK_NULL_HANDLE, &g.image);
    if (r == VK_SUBOPTIMAL_KHR) r = VK_SUCCESS;
    g.slot[g.now].start = k_now();
    return ok(r, "the next picture");
}
bool k_show(bool pattern, const void *push) {
    draw(g.screen_pass, g.frames[g.image], g.screen_width, g.screen_height, pattern ? PIPE_PATTERN : PIPE_SCREEN, push);
    k_stamp();
    if (!send(g.slot[g.now].ready, g.finished[g.image])) return false;
    g.slot[g.now].cpu = k_now() - g.slot[g.now].start;
    g.slot[g.now].shown = !pattern;
    VkPresentTimeGOOGLE time = { ++g.shown_id, 0 };
    VkPresentTimesInfoGOOGLE times = { VK_STRUCTURE_TYPE_PRESENT_TIMES_INFO_GOOGLE, .swapchainCount = 1, .pTimes = &time };
    VkPresentInfoKHR info = { VK_STRUCTURE_TYPE_PRESENT_INFO_KHR, g.has_timing ? &times : NULL, 1, &g.finished[g.image], 1, &g.chain, &g.image, NULL };
    VkResult r = vkQueuePresentKHR(g.queue, &info);
    if (r == VK_SUBOPTIMAL_KHR) r = VK_SUCCESS;
    if (g.has_timing) {
        VkPastPresentationTimingGOOGLE past[64];
        uint32_t n = 64;
        VkResult got = vkGetPastPresentationTimingGOOGLE(g.device, g.chain, &n, past);
        if (got == VK_SUCCESS || got == VK_INCOMPLETE)
            for (uint32_t i = 0; i < n; i++) if ((int32_t)(past[i].presentID - g.shown_from) > 0 && g.shown_count - g.shown_read < 4096) g.shown[g.shown_count++ & 4095] = (int64_t)past[i].actualPresentTime;
    }
    return ok(r, "showing a picture");
}
int64_t k_next_shown(void) { return g.shown_read == g.shown_count ? 0 : g.shown[g.shown_read++ & 4095]; }      // 0: nothing new
void k_forget_shown(void) { g.shown_read = g.shown_count; g.shown_from = g.shown_id; }          // the phone tells about a picture some pictures later: old ones would arrive now
void k_idle(void) { for (int i = 0; i < SLOTS; i++) finish(i); }

// ── End ──────────

static void drop_image(struct Image *i) { vkDestroyImageView(g.device, i->view, NULL); vkDestroyImage(g.device, i->image, NULL); vkFreeMemory(g.device, i->memory, NULL); }
void k_gpu_close(void) {
    hurry_end();
    if (stuck) { memset(&g, 0, sizeof g); return; }                // to wait for it would be forever. The app starts anew, and Android takes everything back
    if (g.device) {
        vkDeviceWaitIdle(g.device);
        for (int i = 0; i < PIPES; i++) vkDestroyPipeline(g.device, g.pipes[i].pipe, NULL);
        for (uint32_t i = 0; i < g.image_count; i++) { vkDestroyFramebuffer(g.device, g.frames[i], NULL); vkDestroyImageView(g.device, g.views[i], NULL); vkDestroySemaphore(g.device, g.finished[i], NULL); }
        if (g.chain) vkDestroySwapchainKHR(g.device, g.chain, NULL);
        vkDestroyFramebuffer(g.device, g.last_frame, NULL);
        vkDestroyRenderPass(g.device, g.last_pass, NULL); vkDestroyRenderPass(g.device, g.screen_pass, NULL);
        drop_image(&g.picture); drop_image(&g.last);
        for (int i = 0; i <= CAMERAS; i++) { vkDestroyBuffer(g.device, g.buffers[i].buffer, NULL); vkFreeMemory(g.device, g.buffers[i].memory, NULL); }
        for (int i = 0; i < SLOTS; i++) { vkDestroyFence(g.device, g.slot[i].done, NULL); vkDestroySemaphore(g.device, g.slot[i].ready, NULL); }
        vkDestroyQueryPool(g.device, g.stamps, NULL); vkDestroyCommandPool(g.device, g.commands, NULL);
        vkDestroySampler(g.device, g.smooth, NULL);
        vkDestroyPipelineCache(g.device, g.cache, NULL);
        vkDestroyDescriptorPool(g.device, g.pool, NULL); vkDestroyPipelineLayout(g.device, g.layout, NULL); vkDestroyDescriptorSetLayout(g.device, g.set_layout, NULL);
        vkDestroyDevice(g.device, NULL);
    }
    if (g.surface && vkDestroySurfaceKHR) vkDestroySurfaceKHR(g.instance, g.surface, NULL);
    if (g.instance && vkDestroyInstance) vkDestroyInstance(g.instance, NULL);
    memset(&g, 0, sizeof g);
}
