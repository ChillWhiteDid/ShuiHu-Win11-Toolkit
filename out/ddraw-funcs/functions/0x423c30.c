// rea decompile_all
// name: FUN_00423c30
// address: 0x423c30
// body: available
// range: 0x423c30-0x423d20 inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void __fastcall FUN_00423c30(undefined4 *param_1)

{
  int iVar1;
  uint uVar2;
  int iVar3;
  undefined4 *puVar4;
  undefined4 *puVar5;
  
  iVar1 = (**(code **)(*(int *)*param_1 + 0x54))
                    ((int *)*param_1,(int)DAT_0044a7d0,(int)DAT_0044a7c6,8,0,0);
  if (iVar1 != 0) {
    iVar1 = GetSystemMetrics(0);
    DAT_0044a7d0 = (short)iVar1;
    iVar1 = GetSystemMetrics(1);
    DAT_0044a7c6 = (short)iVar1;
    return;
  }
  if (DAT_0044a7cc != (int *)0x0) {
    (**(code **)(*DAT_0044a7cc + 8))(DAT_0044a7cc);
    DAT_0044a7cc = (int *)0x0;
  }
  puVar5 = param_1 + 1;
  puVar4 = puVar5;
  for (iVar1 = 0x1b; iVar1 != 0; iVar1 = iVar1 + -1) {
    *puVar4 = 0;
    puVar4 = puVar4 + 1;
  }
  *puVar5 = 0x6c;
  param_1[2] = 1;
  param_1[0x1b] = 0x200;
  iVar1 = (**(code **)(*(int *)*param_1 + 0x18))((int *)*param_1,puVar5,&DAT_0044a7cc,0);
  if (iVar1 == 0) {
    iVar1 = (**(code **)(*DAT_0044a7cc + 100))(DAT_0044a7cc,0,puVar5,0x20,0);
    if (iVar1 == 0) {
      iVar1 = (int)DAT_0044a7d0;
      iVar3 = (int)DAT_0044a7c6;
      puVar5 = (undefined4 *)param_1[10];
      for (uVar2 = (uint)(iVar1 * iVar3) >> 2; uVar2 != 0; uVar2 = uVar2 - 1) {
        *puVar5 = 0;
        puVar5 = puVar5 + 1;
      }
      for (uVar2 = iVar1 * iVar3 & 3; uVar2 != 0; uVar2 = uVar2 - 1) {
        *(undefined1 *)puVar5 = 0;
        puVar5 = (undefined4 *)((int)puVar5 + 1);
      }
      (**(code **)(*DAT_0044a7cc + 0x80))(DAT_0044a7cc,0);
      FUN_00420620(0x448900);
      FUN_00423e00(param_1);
    }
  }
  return;
}

