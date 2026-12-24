Clang compiles the XiangShan Verilator model faster than GCC.

Picker's `mem_direct` is a particularly costly case. Commits [e74be66](https://github.com/XS-MLVP/picker/commit/e74be66186b14cb1273bed587004e68dc03da763) and [d54321f](https://github.com/XS-MLVP/picker/commit/d54321fd135f152c2dafcaaa073e7b61b30e26f8) expanded internal signal exports and added metadata, while the generator still put up to 5,000 records with std::string and std::vector members in one function scope. This made GCC 13's stack-slot analysis especially expensive.

Test result on 7H12 w/ 56 physical cores:

| Build stage | GCC | Clang | GCC (new) | GCC (new) w/ PCH | Clang (new) |
|---|---:|---:|---:|---:|---:|
| Model generation | 20:56 | 18:31 | not applicable | not applicable | not applicable |
| Model compilation | 38:35 | 10:43 | not applicable | not applicable | not applicable |
| `mem_direct` source export | 13:05 | 13:04 | 1:59 | 1:59 | 1:59 |
| `mem_direct` compile, link, and config write | 28:06 | 1:39 | 4:22 | 1:52 | 1:58 |
| **`mem_direct` subtotal** | **41:10** | **14:43** | **6:20** | **3:51** | **3:57** |
| Python bindings and finalization | 0:35 | 0:32 | not applicable | not applicable | not applicable |
| **`make pdb` total** | **1:42:02** | **45:17** | not applicable | not applicable | not applicable |

- GCC is 13.3.0, Clang is 19.1.1
- Old picker is `794e2d9`. Model generation used the same Verilator 5.052 binary with different `--compiler` settings. The `make pdb` totals include initial pydifftest and Picker setup.
- New picker is `8913384` (3.0.2, w/ XS-MLVP/picker#125) and reuse the same Verilator headers and model archive. The non-PCH run passed `MEM_DIRECT_PCH=0`.

XS-MLVP/picker#125 sped up `mem_direct` compilation without affecting model compilation. Clang 19 still faster anyway.

This commit set `CC=clang` and `CXX=clang++` for the XSPdb build in CI.
