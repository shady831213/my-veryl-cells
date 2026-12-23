# Extraction qualification

## my_common_cell 0.5.0 and my_generic_tech_cell 0.3.0

With Veryl `0.23.0+upstream.6e3ab8ad`, the CC and Cranelift runs each
passed 31 common cell tests, three examples and three RAM provider tests.
The provider resolved the common contract from its versioned Git
dependency. The test and example projects used their declared local
overrides. The async queue constraint test passed for both storage
implementations. Both packages built their API documentation.

The [port tests](my_common_cell/tests/src/modules/allocation/slot_pool.veryl)
cover a FIFO, a keyed pool and a custom policy with different issue and
lookup types. The [keyed pool tests](my_common_cell/tests/src/modules/allocation/keyed_slot_pool.veryl)
also cover packed keys with a shared lane but different groups.
The [reorder buffer example](my_common_cell/examples/README.md#reorder-buffer)
was also tested with three isolated mutations. Its checker rejected early
retirement, advancing under backpressure and retaining a completion across
clear and reuse.

Check malformed connections in isolated copies of the corresponding
fixtures. Start from a working instance, change one connection at a time
and require the diagnostic for that connection. The following checks passed
on the development sources.

| Change | Expected rejection |
| --- | --- |
| Swap the plain and keyed slot ports, in either direction | Interface mismatch during SystemVerilog elaboration |
| Give only the lookup side a different named key type, including one of the same width | Interface mismatch during SystemVerilog elaboration |
| Supply a replacement `REQUEST` type parameter to `RegisterPort` | Unknown parameter in Veryl |
| Connect one-bit row indices to a three-row pool | Row width check at time zero |
| Connect a two-bit address or 64-bit word to an eight-row, 32-bit RAM | RAM port check at time zero |
| Connect a 16-bit read port to a four-byte RAM stream adapter | Adapter port check at time zero |
| Set asynchronous queue depth to two or six | Pointer controller depth check at time zero |

On this compiler, `veryl check` reports `mismatch_assignment` for an
explicit `slots: slots` connection but can miss the same mismatch with
the shorthand `slots`. Elaborate the emitted SystemVerilog as well.
An unrelated compilation failure does not establish that a guard works.

## common_cell 0.3.0 and tech_cell_generic 0.1.2

With the `upstream-7e5c4e61-generic-struct` compiler, CC and Cranelift
each passed all 15 common-cell tests and all three generic RAM provider
tests at seed 23 with DUT reuse disabled. A separate 256-row keyed slot
pool test using the published-form Git dependencies passed on both backends.
The compiler embeds the official Veryl standard library. The per-consumer
CDC, timing and physical memory obligations are described in the
[common cell integration guide](my_common_cell/README.md).

## Initial extraction

Initial source extraction was verified on 2026-11-16. Shared source/test bodies
match their recorded originals. Fresh native executions discovered exactly the
expected tests, with zero failed or ignored cases:

| Compiler recipe | Backend requested | Common cells | Generic providers |
| --- | --- | --- | --- |
| 0.22.1-generic-wide | CC | 11 PASS | 3 PASS |
| 0.22.1-generic-wide | Cranelift | 11 PASS | 3 PASS |
| 0.22.1-generic-wide-struct | CC | 11 PASS | 3 PASS |
| 0.22.1-generic-wide-struct | Cranelift | 11 PASS | 3 PASS |

Both used `--backend-validate 1` and `VERYL_DUT_REUSE=0`. A requested backend
can use its documented fallback; this is not a claim of two independent native
engines for every four-state operation. Compiler executables were verified cached
artifacts, not rebuilt for those initial tests. They ran before replacing the
provider's relative dependency with a published Git dependency.

## Published and development graphs

The published provider's native Git dependency passed its three tests. Isolated
consumer migrations passed PCIe51 and PDMA20 native tests, with zero fail/ignore.
PCIe also passed17 exact runtime assertion gates; all81 emitted implementation
SV files were byte-identical to the pre-extraction frozen candidate. PDMA's nine
resource-transport tests and actual package-resource snapshot generation passed.
These are migration checks, not new physical implementation qualifications.

The mixed local/Git development graph exposed upstream identity bug
[#3709](https://github.com/veryl-lang/veryl/issues/3709). The native Git+path override
form panicked on existing tools; keeping pure local paths instead produced
incompatible duplicate contract identities. Neither failure was accepted or
hidden with generated manifests or copied test sources.

The explicit four-patch development recipe in my-veryl fixes this graph while
leaving published consumers' compiler choices unchanged. It passed all11 common
tests and3 generic tests on each requested CC/Cranelift backend, plus the compiler
regressions. Metadata confirmed the two actual local package paths and coherent
edges. Each developer must use a compiler supporting that native override form;
an older consumer recipe is not automatically sufficient for library development.

Run ordinary native development tests from `my_common_cell/tests` and
`my_generic_tech_cell` with the override-capable compiler and explicit
`VERYL_DUT_REUSE=0`. Qualify published consumers separately with their own recipes;
do not silently upgrade them to the library-development recipe. Shared
constraints and checkers still require an integrating project's actual objects,
clocks and reset policy. No new physical CDC/RDC, macro timing, synthesis, power
or complete Port/DMA qualification is claimed by library tests.
