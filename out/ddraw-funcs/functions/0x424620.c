// rea decompile_all
// name: FUN_00424620
// address: 0x424620
// body: available
// range: 0x424620-0x4246a9 inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void __fastcall FUN_00424620(int param_1)

{
  int iVar1;
  int iVar2;
  int iVar3;
  uint uVar4;
  undefined4 *puVar5;
  
  iVar1 = (**(code **)(*DAT_0044a7cc + 0x60))(DAT_0044a7cc);
  if (iVar1 != 0) {
    (**(code **)(*DAT_0044a7cc + 0x6c))(DAT_0044a7cc);
  }
  iVar1 = FUN_004206a0(0x448900);
  iVar2 = (**(code **)(*DAT_0044a7cc + 100))(DAT_0044a7cc,0,param_1 + 4,0x20,0);
  if (iVar2 == 0) {
    iVar3 = (int)DAT_0044a7c6;
    iVar2 = (int)DAT_0044a7d0;
    puVar5 = *(undefined4 **)(param_1 + 0x28);
    for (uVar4 = (uint)(iVar3 * iVar2) >> 2; uVar4 != 0; uVar4 = uVar4 - 1) {
      *puVar5 = 0;
      puVar5 = puVar5 + 1;
    }
    for (uVar4 = iVar3 * iVar2 & 3; uVar4 != 0; uVar4 = uVar4 - 1) {
      *(undefined1 *)puVar5 = 0;
      puVar5 = (undefined4 *)((int)puVar5 + 1);
    }
    (**(code **)(*DAT_0044a7cc + 0x80))(DAT_0044a7cc,0);
    if (iVar1 != 0) {
      FUN_00420600(0x448900);
    }
  }
  return;
}

