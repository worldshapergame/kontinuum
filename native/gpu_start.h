// Starting Vulkan: the chip, its queues, the screen it draws to, and the programs. A piece of gpu.c.

// ── Start ───────────────────────────────────────────────────────────────────────────────

static bool has(const VkExtensionProperties *list, uint32_t n, const char *name) {
    for (uint32_t i = 0; i < n; i++) if (!strcmp(list[i].extensionName, name)) return true;
    return false;
}

static uint32_t memory_kind(uint32_t bits, VkMemoryPropertyFlags want) {
    for (uint32_t i = 0; i < g.memory.memoryTypeCount; i++)
        if ((bits >> i & 1) && (g.memory.memoryTypes[i].propertyFlags & want) == want) return i;
    return UINT32_MAX;
}

// The phone translates every shader for its chip, and that takes a moment. The result lies in a file, so only the first start after an update has to wait for it.
// The file carries what it was made from. While it is used it has another name: should a chip ever stumble over it, the next start begins without it.
char gpu_files[512];                                               // the folder for it. Empty: it is not kept
static uint64_t mix_in(uint64_t h, const void *data, size_t n) { const uint8_t *p = data; while (n--) h = (h ^ *p++) * 0x100000001b3ull; return h; }
static void translated_names(char (*name)[600]) { snprintf(name[0], 600, "%s/shaders.bin", gpu_files); snprintf(name[1], 600, "%s/shaders.used", gpu_files); }
static uint64_t made_from(void) {
    uint64_t h = mix_in(0xcbf29ce484222325ull, &g.about.driverVersion, 4);
    h = mix_in(h, g.about.pipelineCacheUUID, VK_UUID_SIZE);
    for (size_t i = 0; i < sizeof SHADERS / sizeof *SHADERS; i++) h = mix_in(h, SHADERS[i].code, SHADERS[i].size);
    return h;
}
static void load_translated(void) {
    uint64_t head[3] = { 0 };                                      // made from, size, check
    uint8_t *data = NULL;
    if (gpu_files[0]) {
        char name[2][600];
        translated_names(name);
        remove(name[1]);
        FILE *f = rename(name[0], name[1]) == 0 ? fopen(name[1], "rb") : NULL;
        if (f) {
            if (fread(head, 8, 3, f) == 3 && head[0] == made_from() && head[1] < 64u << 20) data = malloc((size_t)head[1] + 1);
            if (data && (fread(data, 1, (size_t)head[1], f) != head[1] || mix_in(0, data, (size_t)head[1]) != head[2])) { free(data); data = NULL; }
            fclose(f);
        }
    }
    VkPipelineCacheCreateInfo info = { VK_STRUCTURE_TYPE_PIPELINE_CACHE_CREATE_INFO, .initialDataSize = data ? (size_t)head[1] : 0, .pInitialData = data };
    if (vkCreatePipelineCache(g.device, &info, NULL, &g.translated) != VK_SUCCESS) g.translated = VK_NULL_HANDLE;
    g.translated_size = data && g.translated ? head[1] : 0;
    free(data);
}
static void keep_translated(void) {                                // when all shaders are there
    size_t n = 0;
    if (!gpu_files[0] || !g.translated || vkGetPipelineCacheData(g.device, g.translated, &n, NULL) != VK_SUCCESS || !n) return;
    char name[2][600];
    translated_names(name);
    if (n == g.translated_size) { rename(name[1], name[0]); return; }       // nothing new
    uint8_t *data = malloc(n);
    if (data && vkGetPipelineCacheData(g.device, g.translated, &n, data) == VK_SUCCESS) {
        uint64_t head[3] = { made_from(), n, mix_in(0, data, n) };
        FILE *f = fopen(name[1], "wb");
        bool fine = f && fwrite(head, 8, 3, f) == 3 && fwrite(data, 1, n, f) == n;
        if (f) fine = !fclose(f) && fine;
        if (fine && rename(name[1], name[0]) == 0) g.translated_size = n;
        else remove(name[1]);
    }
    free(data);
}

bool k_gpu_open(void) {
    step("opening", "Vulkan");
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
    load_translated();

    // One layout for everything.
    VkDescriptorSetLayoutBinding places[BUFFERS];
    uint32_t p = 0;
    VkShaderStageFlags everywhere = VK_SHADER_STAGE_COMPUTE_BIT | VK_SHADER_STAGE_VERTEX_BIT | VK_SHADER_STAGE_FRAGMENT_BIT;
    for (uint32_t i = 0; i < BUFFERS; i++) if (is_memory(i)) places[p++] = (VkDescriptorSetLayoutBinding){ i, VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 1, VK_SHADER_STAGE_COMPUTE_BIT, NULL };
    places[p++] = (VkDescriptorSetLayoutBinding){ AT_PICTURE_WRITE, VK_DESCRIPTOR_TYPE_STORAGE_IMAGE, 1, VK_SHADER_STAGE_COMPUTE_BIT, NULL };
    places[p++] = (VkDescriptorSetLayoutBinding){ AT_PICTURE_READ, VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER, 1, VK_SHADER_STAGE_FRAGMENT_BIT, NULL };
    places[p++] = (VkDescriptorSetLayoutBinding){ CAMERAS, VK_DESCRIPTOR_TYPE_UNIFORM_BUFFER, 1, everywhere, NULL };
    VkDescriptorSetLayoutCreateInfo set = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO, .bindingCount = p, .pBindings = places };
    if (!ok(vkCreateDescriptorSetLayout(g.device, &set, NULL, &g.set_layout), "layout")) return false;
    VkPushConstantRange push = { everywhere, 0, PUSH };
    VkPipelineLayoutCreateInfo layout = { VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO, .setLayoutCount = 1, .pSetLayouts = &g.set_layout, .pushConstantRangeCount = 1, .pPushConstantRanges = &push };
    if (!ok(vkCreatePipelineLayout(g.device, &layout, NULL, &g.layout), "layout")) return false;
    VkDescriptorPoolSize sizes[] = { { VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, BUFFERS - 3 }, { VK_DESCRIPTOR_TYPE_STORAGE_IMAGE, 1 }, { VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER, 1 }, { VK_DESCRIPTOR_TYPE_UNIFORM_BUFFER, 1 } };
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
    return true;
}

void k_gpu_about(Out out) {
    char line[1024];
    snprintf(line, sizeof line, "%s, Vulkan %u.%u.%u, driver %s", g.about.deviceName, VK_API_VERSION_MAJOR(g.about.apiVersion), VK_API_VERSION_MINOR(g.about.apiVersion),
             VK_API_VERSION_PATCH(g.about.apiVersion), g.driver);
    out_text(out, line);
}
bool k_gpu_software(void) { return g.about.deviceType == VK_PHYSICAL_DEVICE_TYPE_CPU; }
bool k_gpu_clock(void) { return g.stamp_bits != 0 && g.stamp_step > 0; }
