// goosec: the pinned Goose compiler, as a small program that turns one Goose file into C. For the phone, where it lies in the app as libgoosec.so.
//   goosec program.goose program.c
// Of Goose's source only what does that is included, in the order of its main.cpp and unchanged. Taken from Agon (native/mod/compiler.cpp).
#include "includes.h"
#include "utils.h"
#include "small_vector.h"
#include "flat_map.h"
#include "lexer.h"
#include "ast.h"
#include "dump.h"
#include "clone.h"
#include "parser.h"
#include "resolve.h"
#include "builtins.h"
#include "gfx.h"
#include "typecheck.h"
#include "typecheck_types.h"
#include "typecheck_exprs.h"
#include "typecheck_expansion.h"
#include "typecheck_flow.h"
#include "typecheck_linear.h"
#include "typecheck_coro.h"
#include "typecheck_calls.h"
#include "typecheck_builtins.h"
#include "typecheck_nodes.h"
#include "optimize.h"
#include "optimize_basecase.h"
#include "optimize_tre.h"
#include "optimize_loops.h"
#include "optimize_reassoc.h"
#include "bce.h"
#include "codegen.h"
#include "codegen_types.h"
#include "codegen_frames.h"
#include "codegen_values.h"
#include "codegen_construct.h"
#include "codegen_stmts.h"
#include "codegen_calls.h"
#include "codegen_builtins.h"
#include "codegen_render.h"
#include "codegen_emit.h"
#include "codegen_stacks.h"
#include "codegen_merge.h"
#include "codegen_coro.h"
#include "codegen_nodes.h"
#include "json.h"
#include "codegen_debugmap.h"
#include "runtime_inline.h"
#include <pthread.h>
#include <stdio.h>

using namespace goose;

extern "C" gs_shaderc_result gs_shaderc_compile(const char *, const char *, int) { return {}; }      // shaders inside Goose programs: not here
extern "C" void gs_shaderc_free(gs_shaderc_result *) {}

namespace {
    // The compiler calls itself as deep as the code is nested, and stops with a message before its stack ends. For that it needs a
    // stack of known size: main.cpp does the same with its RunOnCompilerStack.
    constexpr size_t DEEP = (size_t)64 << 20, SPARE = (size_t)4 << 20;
    struct Deep { const function<bool()> &work; bool fine = false; };
    void run_deep(Deep *d) { stackfloor = StackPointer() - (DEEP - SPARE); d->fine = d->work(); }
    void *deep_main(void *d) { run_deep((Deep *)d); return nullptr; }
    bool deep(const function<bool()> &work) {
        Deep d { work };
        pthread_attr_t how;
        pthread_t thread;
        pthread_attr_init(&how);
        bool started = !pthread_attr_setstacksize(&how, DEEP) && !pthread_create(&thread, &how, deep_main, &d);
        pthread_attr_destroy(&how);
        if (started) pthread_join(thread, nullptr);
        return started && d.fine;
    }

    bool read(const char *path, string &to) {
        FILE *f = fopen(path, "rb");
        if (!f) return false;
        char piece[4096];
        for (size_t n; (n = fread(piece, 1, sizeof piece, f)) > 0;) to.append(piece, n);
        return !fclose(f);
    }
    string runtime(const char *name) {
        for (auto &file : runtime_files) if (string_view(file.name) == name) return string(file.text);
        return "";
    }
    void tell(const Ast &ast, const Diagnostic &d) {
        printf("%s line %d: %s\n", d.where.fileidx >= 0 && d.where.fileidx < (int)ast.sources.size() ? ast.sources[d.where.fileidx].first.c_str() : "", d.where.line, d.message.c_str());
    }
}

int main(int n, char **args) {
    string text, made;
    if (n != 3 || !read(args[1], text)) { printf("goosec program.goose program.c\n"); return 2; }
    Ast ast;
    ast.sink = [&](const Diagnostic &d) { tell(ast, d); };
    auto compile = [&]() -> bool {
        ast.packages.push_back(Package { "program", "", false });
        ast.sources.emplace_back("program.goose", make_unique<string>(text));
        ast.filepkg.push_back(0);
        Parser parser(ast, ast.sources[0].first, *ast.sources[0].second, 0);
        parser.ParseTop();
        if (!parser.imports.empty()) { printf("imports are not possible yet\n"); return false; }
        if (!ast.errors.empty()) return false;
        ResolveTypeNames(ast);
        if (!ast.errors.empty()) return false;
        TypeCheckProgram(ast, true, false);
        if (!ast.errors.empty()) return false;
        Optimizer opt(ast, DEFAULTOPTLEVEL);
        BCE bce(ast);
        bce.RunAll();
        if (!bce.checkfreefails.empty()) throw bce.CheckfreeError();
        string ext = runtime("runtime_ext.h");
        CodeGen cg(ast, ext, {}, false, true, false, 1024, false, false);
        made = cat("#define GS_SEPARATE_RUNTIME 1\n", cg.predefs, "#define GS_STACK_RESERVE ", 64 << 20, "ull\n#define GS_EMBEDDED_JIT 1\n",
                   runtime("jit_c.h"), "\n", runtime("runtime.h"), "\n", cg.head, ext, "\n", cg.result);
        return true;
    };
    bool fine = deep([&]() -> bool {
        try {
            return compile();
        } catch (CompileError &e) {
            if (e.diags.empty()) printf("%s\n", e.msg.c_str());
            for (auto &d : e.diags) tell(ast, d);
        } catch (Abandoned &) {
        }
        return false;
    });
    if (!fine) return 1;
    FILE *f = fopen(args[2], "wb");
    if (!f) { printf("cannot write %s\n", args[2]); return 1; }
    bool whole = fwrite(made.data(), 1, made.size(), f) == made.size();
    return !fclose(f) && whole ? 0 : 1;
}
