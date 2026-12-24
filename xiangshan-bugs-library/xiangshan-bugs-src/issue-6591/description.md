The vector length reported by DiffVecCSRState was previously transported through the CSR ROB commit bundle. That path is only needed by difftest and leaves an unnecessary VL signal in the normal CSR commit interface.

Read the difftest VL from the rename-side physical register state instead and route it through VpuCsrIO, the CSR wrapper, and NewCSR. Delay the value in NewCSR as before when assigning DiffVecCSRState.vl, preserving the existing difftest timing.

Guard the new diffVl ports and connections with basicDebugEn. This removes the difftest-only transport from non-debug builds and allows configurations without the vector diff output to elaborate without dereferencing an absent Option.

Also remove the unused vl field from CSRBundles.RobCommitCSRBundle and its associated CSR wrapper connection.
