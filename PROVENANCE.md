# Source provenance

Initial extraction, 2026-11-16:

- Cell implementations, tests, package constraints/checkers and documentation from
  [pdma 34aaccff](https://github.com/shady831213/pdma/tree/34aaccff/rtl).
  The original imported base is recorded in `my_common_cell/upstream.sha256` and
  `my_common_cell/README.md`; it predates PDMA's added CDC cells.
- [AgeOrder](my_common_cell/src/modules/selection/age_order.veryl) and its native test from
  [pcie_modeling 1bfc188](https://github.com/shady831213/pcie_modeling/tree/1bfc188/rtl/common_cell).
- The slice timing/storage and selection/age contracts from that project's
  common-cell README are retained under `my_common_cell/docs`. Consumer-specific
  chronology and retired Port examples stay in their original Git history.

The shared twelve common-cell implementation files, eight common test/support
files and seven generic-provider implementation/test files had identical bytes
in both source projects. The extraction preserves all cell RTL/test bodies and
all PDMA instance-scoped Tcl/checker bodies. Only ownership documentation and
native publishing/dependency metadata are adjusted.

`my_common_cell/upstream.sha256` is a historical import record relative to the
original `rtl` directory, not a complete hash of this repository's current files.
No external checkout is needed to build the library. New qualification results
are recorded separately; inherited downstream signoff is not transferred here.

The AXI4-Lite frontend in `my_common_cell/src/modules/bus` derives from the register frontend
in [PDMA's configurable DMA checkpoint](https://github.com/shady831213/pdma/tree/4c59e98e/rtl/src/dma).
The integrating target implements register storage, access permissions and side effects.

The pointer publication and read-ahead timing of AsyncQueueControl follow the
[Veryl standard asynchronous FIFO](https://github.com/veryl-lang/veryl/blob/75c47070ca1f89428390229c3502df409e139645/crates/std/veryl/src/async_fifo/async_fifo.veryl).
It instantiates the standard Gray encoders, decoders and synchronizers. The
register array and dual-clock RAM adapter both consume its storage strobes.
