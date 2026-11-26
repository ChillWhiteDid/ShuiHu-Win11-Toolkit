// rea decompile_all
// name: FUN_00423f40
// address: 0x423f40
// body: available
// range: 0x423f40-0x424006 inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void __fastcall FUN_00423f40(int param_1)

{
  undefined1 *puVar1;
  int iVar2;
  byte *pbVar3;
  int iVar4;
  undefined1 local_400 [1024];
  
  if ((DAT_0044a7c4 != '\0') && (*(int *)(param_1 + 0x70) != 0)) {
    iVar4 = 0;
    do {
      iVar2 = 0x100;
      puVar1 = local_400 + 2;
      pbVar3 = (byte *)(param_1 + 0x76);
      do {
        puVar1[1] = 0;
        puVar1[-2] = (char)((int)((uint)pbVar3[-2] * iVar4 +
                                 ((int)((uint)pbVar3[-2] * iVar4) >> 0x1f & 0x3fU)) >> 6);
        puVar1[-1] = (char)((int)((uint)pbVar3[-1] * iVar4 +
                                 ((int)((uint)pbVar3[-1] * iVar4) >> 0x1f & 0x3fU)) >> 6);
        *puVar1 = (char)((int)((uint)*pbVar3 * iVar4 +
                              ((int)((uint)*pbVar3 * iVar4) >> 0x1f & 0x3fU)) >> 6);
        iVar2 = iVar2 + -1;
        puVar1 = puVar1 + 4;
        pbVar3 = pbVar3 + 4;
      } while (iVar2 != 0);
      (**(code **)(**(int **)(param_1 + 0x70) + 0x18))
                (*(int **)(param_1 + 0x70),0,0,0x100,local_400);
      (**(code **)(*DAT_0044a7cc + 0x7c))(DAT_0044a7cc,*(undefined4 *)(param_1 + 0x70));
      FUN_00423a50(1);
      iVar4 = iVar4 + 1;
    } while (iVar4 < 0x41);
    DAT_0044a7c4 = '\0';
  }
  return;
}

