# Sources

**Read** means I opened the page, code or data myself. **Summary** means I only saw a search summary. Those get read in full before we build on them.

## Your own projects

| Source | What we take | |
| --- | --- | --- |
| Specter (MIT) | Light in real units, sky, metals, filter, test scenes. It has no Nanite-like system | Read |
| Agon, side branch 0.0.32 | Build scripts, C layer, mod building, measurements of your phone | Read |
| Trivox | Lessons about slow shader maths on phones. No code | Read |

## Phone and tools

| Source | What it told us | |
| --- | --- | --- |
| [Goose](https://github.com/aardappel/goose), Apache-2.0 | The language, version 2026.6 | Read |
| [Mesa driver data](https://gitlab.freedesktop.org/mesa/mesa/-/blob/main/src/freedreno/common/freedreno_devices.py) | Adreno 810 has no ray tracing hardware | Read |
| [Mesa 26.3.3, the open compiler for Adreno chips](https://archive.mesa3d.org/) | How many slow moves my shaders need on an Adreno 810: [the start](17-THE-START.md) | Ran it here on 29 December 2026. It is not the compiler of the phone |
| [NanoReview](https://nanoreview.net/en/soc/qualcomm-snapdragon-7s-gen-4) | About 589 GFLOPS | Summary |
| [Flutter issue 160952](https://github.com/flutter/flutter/issues/160952), [Hyper120](https://github.com/Rohan-Reyes/Hyper120) | Xiaomi's 60 Hz limit for games | Summary |
| [Android thermal API](https://developer.android.com/games/optimize/adpf/thermal) | How to see heat coming | Summary |
| [Android performance hints](https://developer.android.com/ndk/reference/group/a-performance-hint) | How an app tells the system how long a picture may take and how long the chip needed | Read |
| [Game Super Resolution 2](https://www.qualcomm.com/developer/blog/2024/10/introducing-snapdragon-game-super-resolution-2), BSD-3 | Upscaler | Summary |
| [Loading code on Android](https://github.com/agnostic-apollo/Android-Docs/blob/master/site/pages/en/projects/docs/apps/processes/app-data-file-execute-restrictions.md) | An app may load libraries it built itself | Summary |

## World and geometry

| Source | What we take | |
| --- | --- | --- |
| [Nanite, Karis 2021](https://advances.realtimerendering.com/s2021/Karis_Nanite_SIGGRAPH_Advances_2021_final.pdf) | Detail chosen by its error in pixels | Summary |
| [Nanite Foliage](https://dev.epicgames.com/documentation/unreal-engine/nanite-foliage) | Pixel-sized voxels for far things | Summary |
| [Guide to 64-trees](https://dubiousconst282.github.io/2024/10/03/voxel-ray-tracing/) | The 12-byte node and three tricks that made its rays about 2.7 times faster | Read |
| [HashDAG 2020](https://github.com/Phyronnaz/HashDAG), MIT | Editing a tree that shares equal parts | Summary |
| [Transform-aware DAGs 2025](https://dl.acm.org/doi/10.1145/3728301) | Sharing turned and mirrored parts | Summary |
| [Aokana 2025](https://arxiv.org/abs/2505.02017) | Open worlds of voxels on the graphics chip. It uses chunks, we do not | Summary |

## Light

| Source | What we take | |
| --- | --- | --- |
| [SHaRC, in NVIDIA's RTXPT](https://github.com/NVIDIA-RTX/RTXPT/blob/main/Docs/intro-sample.md) | The idea of light remembered in the world. Its licence is special, so no code | Summary |
| [GI-1.0](https://arxiv.org/pdf/2310.19855) | Two levels of remembered light | Summary |
| [Radiance caching on phones 2026](https://onlinelibrary.wiley.com/doi/10.1111/cgf.70537) | Shows that it can work on phones, at "interactive" speed | Summary |

## Physics

| Source | What we take | |
| --- | --- | --- |
| [AVBD 2025](https://graphics.cs.utah.edu/research/projects/avbd/Augmented_VBD-SIGGRAPH25.pdf), [code](https://github.com/savant117/avbd-demo3d) MIT | Solver for full solids | Summary |
| [Box3D](https://box2d.org/posts/2026/06/announcing-box3d/), MIT | The engine we must beat | Read |
| [Adaptive Merging 2020](https://eulaliecoevoet.github.io/AdaptiveMerging/) | Groups that move as one | Summary |
| [Hybrid Grains 2018](http://www.cs.columbia.edu/~smith/hybrid_grains/) | Solids and streams side by side | Summary |
| [Adaptive sampling of grains 2025](https://onlinelibrary.wiley.com/doi/10.1002/cav.70062) | Guided grains | Summary |
| [Breaking Good](https://arxiv.org/abs/2111.05249) | A coarse frame around a detailed shape, for breaking | Summary |
| [Water on an octree 2004](https://dl.acm.org/doi/10.1145/1015706.1015745) | Flow on cells of different sizes | Summary |

Before any code is copied, I check its licence again and list it in the game.
