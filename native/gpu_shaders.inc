// A part of gpu.c, which includes it: the programs for the graphics chip, translated ahead and kept in a file.
// ── Shaders, compiled ahead ─────────────────────────────────────────────────────────────
// The driver turns each shader into the language of its chip, and that takes most of the time of a start. So several threads do it side by side while the rest is prepared, and the
// result is kept in a file: the next start only reads it. The file belongs to one driver and one version of the game. If anything about it is wrong, it is simply made again.

char gpu_folder[512];
enum { THREADS = 4, CACHE_MOST = 64 << 20 };
typedef struct { char magic[4]; uint32_t bytes, sum, vendor, device, driver; } CacheHead;
static struct {
    pthread_mutex_t lock; pthread_cond_t ready;
    pthread_t thread[THREADS], saver;
    int threads, next, done;
    bool saving;
    VkPipeline pipe[PIPES];
    char state[PIPES];                                             // 0: waits, 1: somebody makes it, 2: done
} ahead = { .lock = PTHREAD_MUTEX_INITIALIZER, .ready = PTHREAD_COND_INITIALIZER };
static const char *const AHEAD[] = { "ray", "ray_edits", "first", "grow", "make", "chain", "cut", "bounce", "sun", "scout", "settle", "fill", "thick", "glow", "shade", "move", "plan" };      // the slowest first
enum { AHEADS = sizeof AHEAD / sizeof *AHEAD };

static uint32_t sum_of(const uint8_t *data, size_t n) { uint32_t h = 2166136261u; for (size_t i = 0; i < n; i++) h = (h ^ data[i]) * 16777619u; return h; }
static CacheHead head_of(const uint8_t *data, size_t n) {
    uint32_t code = 0;
    for (size_t i = 0; i < sizeof SHADERS / sizeof *SHADERS; i++) code = code * 31 + sum_of((const uint8_t *)SHADERS[i].code, SHADERS[i].size);
    return (CacheHead){ { 'K', 'O', 'P', '1' }, (uint32_t)n, sum_of(data, n), g.about.vendorID, g.about.deviceID, g.about.driverVersion ^ code };
}
static void cache_open(void) {
    char path[600];
    uint8_t *data = NULL;
    CacheHead head;
    snprintf(path, sizeof path, "%s/shaders.bin", gpu_folder);
    FILE *f = gpu_folder[0] ? fopen(path, "rb") : NULL;
    g.cached = 0;
    if (f) {
        if (fread(&head, sizeof head, 1, f) == 1 && head.bytes > 0 && head.bytes < CACHE_MOST && (data = malloc(head.bytes)) && fread(data, 1, head.bytes, f) == head.bytes) {
            CacheHead right = head_of(data, head.bytes);
            if (!memcmp(&right, &head, sizeof head)) g.cached = head.bytes;
        }
        fclose(f);
    }
    VkPipelineCacheCreateInfo info = { VK_STRUCTURE_TYPE_PIPELINE_CACHE_CREATE_INFO, .initialDataSize = g.cached, .pInitialData = data };
    if (vkCreatePipelineCache(g.device, &info, NULL, &g.cache) != VK_SUCCESS) {
        info.initialDataSize = g.cached = 0;
        if (vkCreatePipelineCache(g.device, &info, NULL, &g.cache) != VK_SUCCESS) g.cache = VK_NULL_HANDLE;
    }
    free(data);
}
static void *cache_save(void *nothing) {
    (void)nothing;
    size_t n = 0;
    if (vkGetPipelineCacheData(g.device, g.cache, &n, NULL) != VK_SUCCESS || n == g.cached || n == 0 || n > CACHE_MOST) return NULL;
    uint8_t *data = malloc(n);
    if (data && vkGetPipelineCacheData(g.device, g.cache, &n, data) == VK_SUCCESS) {
        char path[600], fresh[600];
        snprintf(path, sizeof path, "%s/shaders.bin", gpu_folder); snprintf(fresh, sizeof fresh, "%s/shaders.new", gpu_folder);
        CacheHead head = head_of(data, n);
        FILE *f = fopen(fresh, "wb");
        if (f) {
            bool fine = fwrite(&head, sizeof head, 1, f) == 1 && fwrite(data, 1, n, f) == n;
            if (fclose(f) == 0 && fine && rename(fresh, path) == 0) g.cached = n; else remove(fresh);
        }
    }
    free(data);
    return NULL;
}

static VkPipeline compile(const char *name) {
    VkShaderModule code = module_of(name);
    VkPipeline pipe = VK_NULL_HANDLE;
    if (!code) return pipe;
    VkComputePipelineCreateInfo info = { VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO, .layout = g.layout,
        .stage = { VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_COMPUTE_BIT, .module = code, .pName = "main" } };
    ok(vkCreateComputePipelines(g.device, g.cache, 1, &info, NULL, &pipe), name);
    vkDestroyShaderModule(g.device, code, NULL);
    return pipe;
}
static void *compile_ahead(void *nothing) {
    (void)nothing;
    pthread_mutex_lock(&ahead.lock);
    while (ahead.next < AHEADS) {
        int i = ahead.next++;
        if (ahead.state[i]) continue;
        ahead.state[i] = 1;
        pthread_mutex_unlock(&ahead.lock);
        VkPipeline pipe = compile(AHEAD[i]);
        pthread_mutex_lock(&ahead.lock);
        ahead.pipe[i] = pipe; ahead.state[i] = 2;
        pthread_cond_broadcast(&ahead.ready);
    }
    pthread_mutex_unlock(&ahead.lock);
    return NULL;
}
static void ahead_begin(void) {
    memset(ahead.pipe, 0, sizeof ahead.pipe); memset(ahead.state, 0, sizeof ahead.state);
    ahead.next = ahead.threads = 0; ahead.saving = false;
    for (int i = 0; i < THREADS; i++) if (pthread_create(&ahead.thread[ahead.threads], NULL, compile_ahead, NULL) == 0) ahead.threads++;
}
static void ahead_end(void) {
    pthread_mutex_lock(&ahead.lock);
    ahead.next = AHEADS;                                           // nobody begins another one
    pthread_mutex_unlock(&ahead.lock);
    for (int i = 0; i < ahead.threads; i++) pthread_join(ahead.thread[i], NULL);
    ahead.threads = 0;
    if (ahead.saving) pthread_join(ahead.saver, NULL);
    ahead.saving = false;
    for (int i = 0; i < AHEADS; i++) if (ahead.pipe[i]) { vkDestroyPipeline(g.device, ahead.pipe[i], NULL); ahead.pipe[i] = VK_NULL_HANDLE; }      // nobody wanted this one
}
// The one of this name, if a thread makes it or has made it.
static bool made_ahead(const char *name, VkPipeline *pipe) {
    for (int i = 0; i < AHEADS; i++) if (!strcmp(AHEAD[i], name)) {
        pthread_mutex_lock(&ahead.lock);
        bool mine = ahead.threads == 0 || ahead.state[i] == 0;     // not begun yet: then this thread does it
        if (mine) ahead.state[i] = 1;
        else while (ahead.state[i] != 2) pthread_cond_wait(&ahead.ready, &ahead.lock);
        *pipe = ahead.pipe[i]; ahead.pipe[i] = VK_NULL_HANDLE;
        pthread_mutex_unlock(&ahead.lock);
        return !mine;
    }
    return false;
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

    for (int t = 0; t < 2; t++) {
        VkDescriptorBufferInfo b[BUFFERS];
        VkWriteDescriptorSet w[BUFFERS];
        uint32_t n = 0;
        for (uint32_t i = 0; i < BUFFERS; i++) {
            VkBuffer from = g.buffers[i == 0 && t == 1 ? 7 : i].buffer;
            if (!from) continue;
            b[i] = (VkDescriptorBufferInfo){ from, 0, VK_WHOLE_SIZE };
            w[n++] = (VkWriteDescriptorSet){ VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = g.set[t], .dstBinding = i, .descriptorCount = 1,
                .descriptorType = i == CAMERAS ? VK_DESCRIPTOR_TYPE_UNIFORM_BUFFER : VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, .pBufferInfo = &b[i] };
        }
        VkDescriptorImageInfo images[2] = { { VK_NULL_HANDLE, g.picture.view, VK_IMAGE_LAYOUT_GENERAL }, { g.smooth, g.picture.view, VK_IMAGE_LAYOUT_GENERAL } };
        for (uint32_t i = 0; i < 2; i++)
            w[n++] = (VkWriteDescriptorSet){ VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = g.set[t], .dstBinding = i ? AT_PICTURE_READ : AT_PICTURE_WRITE, .descriptorCount = 1,
                .descriptorType = i ? VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER : VK_DESCRIPTOR_TYPE_STORAGE_IMAGE, .pImageInfo = &images[i] };
        vkUpdateDescriptorSets(g.device, n, w, 0, NULL);
    }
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
    if (!made_ahead(text, &g.pipes[i].pipe)) g.pipes[i].pipe = compile(text);
    if (!g.pipes[i].pipe) return -1;
    strcpy(g.pipes[i].name, text);
    return i;
}
