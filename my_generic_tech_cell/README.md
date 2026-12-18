# Generic RAM providers

These technology-independent RTL providers implement the contracts in
`my_common_cell`. Their original source and tests are recorded in
[the import history](../PROVENANCE.md). No physical macro, library, tool
deployment or process configuration is included.

Keeping providers separate lets consumers select a later technology implementation
through the existing generic module interface. `my_common_cell` does not depend on
this project; consumers and the common-cell tests select these providers explicitly.
The providers check the port dimensions at time zero, including when
used directly. Use positive `DEPTH` and `WIDTH`, an address width of
`max(1, ceil(log2(DEPTH)))`, and a data and mask width of `WIDTH`.
The client must keep enabled addresses in range for non-power-of-two depths.
Generic synthesis does not imply SRAM-macro PPA.

Use the integrating project's qualified compiler with generic module parameter
support. From this package directory, run:

```sh
VERYL_DUT_REUSE=0 veryl test
VERYL_DUT_REUSE=0 veryl test --backend cranelift
```
