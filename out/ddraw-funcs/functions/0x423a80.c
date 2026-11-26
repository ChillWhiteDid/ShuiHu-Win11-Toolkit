// rea decompile_all
// name: FUN_00423a80
// address: 0x423a80
// body: available
// range: 0x423a80-0x423abc inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


undefined4 * __fastcall FUN_00423a80(undefined4 *param_1)

{
  DAT_0044a7c8 = 0;
  *param_1 = 0;
  DAT_0044a7cc = 0;
  param_1[0x1c] = 0;
  DAT_0044a7c4 = 1;
  DAT_0044a7d0 = 0x280;
  DAT_0044a7c6 = 0x1e0;
  FUN_00424160((int)param_1);
  FUN_004242c0();
  return param_1;
}

