# my-veryl-cells

Reusable Veryl cells and their observable contracts. Native projects:

- `my_common_cell`: typed slot pools, bounded selection, age ordering, byte
  realignment, stream width conversion, RAM contracts and provider wrappers,
  CDC mailboxes, asynchronous queues and
  an [AXI4-Lite register frontend](my_common_cell/docs/bus.md).
- [my_common_cell/examples](my_common_cell/examples) demonstrates a reorder
  buffer, packet alignment and width conversion between synchronous RAM ports.
- `my_generic_tech_cell`: behavioral RAM providers implementing those contracts.
- `my_common_cell/tests`: independent native tests selecting the generic providers.

Each cell owns its tests and any instance-scoped constraints or passive checkers.
The integrating design owns clocks, reset/drain policy, IO budgets, technology
selection, instance bindings and physical qualification. Loading a constraint
package does not apply exceptions or waive findings. Optional resource declarations
do not require a particular project flow or the `my-veryl` repository.

The library tests use the `upstream-6e3ab8ad` compiler
recipe from [my-veryl](https://github.com/shady831213/my-veryl). It embeds
the official Veryl standard library. Library tests select the local common
cells and RAM provider through native root dependency overrides. Consumers
choose their own compatible compiler and use the published package versions.

```sh
cd my_common_cell/tests
VERYL_DUT_REUSE=0 veryl test
cd ../examples
VERYL_DUT_REUSE=0 veryl test
cd ../../my_generic_tech_cell
VERYL_DUT_REUSE=0 veryl test
```

Sources and unit tests retain native project discovery and dependencies. No
generated project manifests, copied test source trees or custom RTL filelists.
Consumers can pin both packages and commit the generated `Veryl.lock`.

```toml
[dependencies]
my_common_cell = {git = "https://github.com/shady831213/my-veryl-cells", version = "=0.5.0"}
my_generic_tech_cell = {git = "https://github.com/shady831213/my-veryl-cells", version = "=0.3.0"}
```

The common-cell test project uses both packages from this checkout. The
examples use the local common package. Veryl applies these development
overrides only at the root of each project. The provider depends on the
published common contract. `Veryl.pub` records release commits. The
original `common_cell` and `tech_cell_generic` catalogs retain their
published versions for existing consumers.
See [cell contracts](my_common_cell/README.md), [generic providers](my_generic_tech_cell/README.md)
and [provenance](PROVENANCE.md). Reuse is explicit and versioned, never an automatic
sync from a consumer checkout. Generic RAM simulation or synthesis is not macro PPA.

Project-authored material is MIT OR Apache-2.0; imported notices remain applicable.
No vendor RTL, proprietary memory macro, technology library or deployment settings
are included. Future proprietary providers belong in appropriately controlled
repositories and implement the same public contracts.
