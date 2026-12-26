// Stage 0: code that the app makes itself. A Goose text becomes C with Goose's own compiler (a program of its own, native/goosec.cpp), the C becomes
// machine code with TinyCC (native/maker.c), and it runs inside the app. Mods will work like this.
#include "gpu.h"
#include "make.h"
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>
extern char **environ;

char make_programs[512], make_files[512];                          // where the installed programs lie, and where the app may write
static const Maker *maker;
static int64_t (*made)(int64_t);

static bool write_file(const char *path, const void *data, size_t n) {
    FILE *f = fopen(path, "wb");
    if (!f) return false;
    bool fine = fwrite(data, 1, n, f) == n;
    return !fclose(f) && fine;
}

bool k_translate(Bytes goose) {
    char from[600], to[600], program[600];
    snprintf(from, sizeof from, "%s/trial.goose", make_files);
    snprintf(to, sizeof to, "%s/trial.c", make_files);
    snprintf(program, sizeof program, "%s/libgoosec.so", make_programs);
    unlink(to);
    if (!write_file(from, goose.data, (size_t)goose.len)) { trouble("cannot write %s", from); return false; }
    int ends[2];
    if (pipe(ends)) { trouble("no pipe: %s", strerror(errno)); return false; }
    posix_spawn_file_actions_t files;
    posix_spawn_file_actions_init(&files);
    posix_spawn_file_actions_addopen(&files, 0, "/dev/null", O_RDONLY, 0);
    posix_spawn_file_actions_adddup2(&files, ends[1], 1);
    posix_spawn_file_actions_adddup2(&files, ends[1], 2);
    posix_spawn_file_actions_addclose(&files, ends[0]);
    posix_spawnattr_t how;
    posix_spawnattr_init(&how);
    sigset_t none;
    sigemptyset(&none);
    posix_spawnattr_setsigmask(&how, &none);
    posix_spawnattr_setflags(&how, POSIX_SPAWN_SETSIGMASK);
    char *args[] = { program, from, to, NULL };
    pid_t child;
    int problem = posix_spawn(&child, program, &files, &how, args, environ);
    posix_spawn_file_actions_destroy(&files);
    posix_spawnattr_destroy(&how);
    close(ends[1]);
    if (problem) { close(ends[0]); trouble("the Goose compiler does not start: %s", strerror(problem)); return false; }
    char said[400];
    size_t n = 0;
    for (;;) {
        char rest[200];
        ssize_t got = n < sizeof said - 1 ? read(ends[0], said + n, sizeof said - 1 - n) : read(ends[0], rest, sizeof rest);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) break;
        if (n < sizeof said - 1) n += (size_t)got;
    }
    said[n] = 0;
    close(ends[0]);
    int status = 0;
    while (waitpid(child, &status, 0) < 0 && errno == EINTR) { }
    if (!WIFEXITED(status) || WEXITSTATUS(status)) { trouble("the Goose compiler ended with %d: %s", status, said); return false; }
    return true;
}

static bool open_maker(void) {
    if (maker) return true;
    char path[600];
    snprintf(path, sizeof path, "%s/libmaker.so", make_programs);
    void *library = dlopen(path, RTLD_NOW | RTLD_LOCAL);
    if (!library) { trouble("libmaker.so: %s", dlerror()); return false; }
    GetMaker get = NULL;
    void *f = dlsym(library, "kontinuum_maker");
    memcpy(&get, &f, sizeof f);
    if (get) maker = get();
    if (!maker) trouble("libmaker.so is empty");
    return maker != NULL;
}

bool k_build_here(void) {
    if (!open_maker()) return false;
    char path[600], said[400];
    snprintf(path, sizeof path, "%s/trial.c", make_files);
    FILE *f = fopen(path, "rb");
    if (!f) { trouble("the Goose compiler wrote nothing"); return false; }
    fseek(f, 0, SEEK_END);
    long size = ftell(f);
    rewind(f);
    char *c = malloc((size_t)size + 1);
    size_t n = c ? fread(c, 1, (size_t)size, f) : 0;
    fclose(f);
    if (!c) return false;
    c[n] = 0;
    bool fine = maker->build(c, said, sizeof said);
    free(c);
    if (!fine) { trouble("machine code in memory: %s", said); return false; }
    void *g = maker->find("trial");
    memcpy(&made, &g, sizeof g);
    if (!made) trouble("the program that was made has no trial");
    return made != NULL;
}
int64_t k_call_made(int64_t n) { return made ? made(n) : 0; }

// A library file that the app writes itself and then loads.
bool k_build_file(void) {
    if (!open_maker()) return false;
    char path[600], said[400];
    snprintf(path, sizeof path, "%s/libown.so", make_files);
    unlink(path);
    if (!maker->build_file("int own_answer(int a) { int i, s = 0; for (i = 0; i < a; i++) s += i * i; return s; }\n", path, said, sizeof said)) { trouble("a library file: %s", said); return false; }
    void *library = dlopen(path, RTLD_NOW | RTLD_LOCAL);
    if (!library) { trouble("the library that was made does not load: %s", dlerror()); return false; }
    int (*answer)(int) = NULL;
    void *f = dlsym(library, "own_answer");
    memcpy(&answer, &f, sizeof f);
    return answer && answer(10) == 285;
}
