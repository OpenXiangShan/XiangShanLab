# Host libstdc++ TLS shim for static EMU + Spike

The indexed `emu-b381818d9242cd587d9e9ebf8567ad62bfd1d15b` is a statically
linked x86-64 executable (`-static`). It loads the unmodified
`run/references/ready-spike.so` via `dlopen()`. When Spike throws a C++
exception for a guest illegal-instruction trap, libstdc++'s
`__cxa_get_globals()` calls `__tls_get_addr()` in the `ld-linux-x86-64.so.2`
DSO loaded inside the static process. That DSO's TLS state is not the static
glibc's state, so `__tls_get_addr()` returns NULL and `__cxa_throw()` crashes
with SIGSEGV (exit 139).

`libstdc++.so.6` here is a copy of the host
`/lib/x86_64-linux-gnu/libstdc++.so.6.0.33` with only the following changes:

- `__cxa_get_globals` (`0xba0e0`) and `__cxa_get_globals_fast` (`0xba0c0`) are
  replaced by `lea rax, [0x27e000]; ret` stubs, returning static zeroed
  storage instead of calling `__tls_get_addr`.
- The RW LOAD segment's `p_memsz` is enlarged from `0x10e30` to `0x12000` so
  the new BSS page at `0x27e000` is mapped.

The EMU binary, `ready-spike.so`, and the guest image are not modified.
Difftest execution is single-threaded, so static EH globals are semantically
equivalent to per-thread EH globals for this run.

SHA256:

- Original host libstdc++: `a0a19f42e7000e42d63823b037626f771c2ee79be75869aed9bb16b011cc70e1`
- Patched shim `libstdc++.so.6`: `de57417c8e20b73e1ae1ad25ac52ecee0f1c39ce5557f4169263a70a0c07fcc6`

Recreate with:

```bash
python3 build_host_shim.py --output ./libstdc++.so.6
LD_LIBRARY_PATH="$PWD" <emu> -b 0 -e 0 -i <image> --diff <ready-spike.so>
```
