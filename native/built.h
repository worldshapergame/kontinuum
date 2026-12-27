// Shaders that were compiled before, kept in a file. A part of native/gpu.c, which includes it in the middle.

// The file belongs to this app, this chip and this driver: anything else in it is not given to the driver.
char gpu_files[512];                                               // the folder for it. Empty: nothing is kept
typedef struct { char what[8]; uint32_t chip, driver, version, sum; uint64_t size; uint8_t id[VK_UUID_SIZE]; } BuiltHead;
static uint32_t sum_of(const uint8_t *data, size_t n) { uint32_t h = 2166136261u; for (size_t i = 0; i < n; i++) h = (h ^ data[i]) * 16777619u; return h; }
static uint32_t of_shaders(void) { uint32_t sum = 0; for (size_t i = 0; i < sizeof SHADERS / sizeof *SHADERS; i++) sum = sum * 31 + sum_of((const uint8_t *)SHADERS[i].code, SHADERS[i].size); return sum; }
static BuiltHead built_head(const uint8_t *data, size_t n) {
    BuiltHead h = { "KSHADER", g.about.deviceID, g.about.driverVersion, of_shaders(), sum_of(data, n), n, { 0 } };
    memcpy(h.id, g.about.pipelineCacheUUID, VK_UUID_SIZE);
    return h;
}
static void open_built(void) {
    uint8_t *data = NULL;
    BuiltHead h = { 0 };
    char path[600];
    snprintf(path, sizeof path, "%s/shaders.cache", gpu_files);
    FILE *f = gpu_files[0] ? fopen(path, "rb") : NULL;
    if (f) {
        if (fread(&h, 1, sizeof h, f) == sizeof h && h.size > 0 && h.size < 256u << 20) data = malloc((size_t)h.size);
        if (data) {
            BuiltHead right = { 0 };
            if (fread(data, 1, (size_t)h.size, f) == h.size) right = built_head(data, (size_t)h.size);
            if (memcmp(&right, &h, sizeof h)) { free(data); data = NULL; }
        }
        fclose(f);
    }
    VkPipelineCacheCreateInfo info = { VK_STRUCTURE_TYPE_PIPELINE_CACHE_CREATE_INFO, .initialDataSize = data ? (size_t)h.size : 0, .pInitialData = data };
    if (vkCreatePipelineCache(g.device, &info, NULL, &g.built) != VK_SUCCESS) g.built = VK_NULL_HANDLE;      // then everything is compiled, as before
    g.built_old = data && g.built;
    g.built_before = g.built_old ? h.size : 0;
    free(data);
}
bool k_shaders_known(void) { return g.built_old; }
// Writes the file, when there is something new to write.
void k_shaders_keep(void) {
    size_t n = 0;
    if (!g.built || !gpu_files[0] || vkGetPipelineCacheData(g.device, g.built, &n, NULL) != VK_SUCCESS || !n || n == g.built_before) return;
    uint8_t *data = malloc(n);
    char path[600], next[610];
    snprintf(path, sizeof path, "%s/shaders.cache", gpu_files);
    snprintf(next, sizeof next, "%s.new", path);
    if (data && vkGetPipelineCacheData(g.device, g.built, &n, data) == VK_SUCCESS) {
        BuiltHead h = built_head(data, n);
        FILE *f = fopen(next, "wb");
        if (f) {
            bool good = fwrite(&h, 1, sizeof h, f) == sizeof h && fwrite(data, 1, n, f) == n;
            good = !fclose(f) && good;
            if (good && !rename(next, path)) g.built_before = n; else remove(next);
        }
    }
    free(data);
}
