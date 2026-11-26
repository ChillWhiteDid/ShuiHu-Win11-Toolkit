// rea decompile_all
// name: FUN_00423e50
// address: 0x423e50
// body: available
// range: 0x423e50-0x423f3a inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void __fastcall FUN_00423e50(int param_1)

{
  byte bVar1;
  int iVar2;
  byte *pbVar3;
  int iVar4;
  byte *pbVar5;
  int iVar6;
  undefined1 local_400 [2];
  byte abStack_3fe [1022];
  
  if ((DAT_0044a7c4 == '\0') && (*(int *)(param_1 + 0x70) != 0)) {
    iVar6 = 0;
    do {
      iVar4 = 0x100;
      pbVar3 = (byte *)(param_1 + 0x74) + (int)(abStack_3fe + (-0x74 - param_1));
      pbVar5 = (byte *)(param_1 + 0x74);
      do {
        bVar1 = *pbVar5;
        pbVar3[1] = 0;
        iVar2 = (uint)bVar1 * iVar6;
        pbVar3[-2] = bVar1 - (char)((int)(iVar2 + (iVar2 >> 0x1f & 0x3fU)) >> 6);
        iVar2 = (uint)pbVar5[1] * iVar6;
        pbVar3[-1] = pbVar5[1] - (char)((int)(iVar2 + (iVar2 >> 0x1f & 0x3fU)) >> 6);
        iVar2 = (uint)pbVar5[2] * iVar6;
        iVar4 = iVar4 + -1;
        *pbVar3 = pbVar5[2] - (char)((int)(iVar2 + (iVar2 >> 0x1f & 0x3fU)) >> 6);
        pbVar3 = pbVar3 + 4;
        pbVar5 = pbVar5 + 4;
      } while (iVar4 != 0);
      (**(code **)(**(int **)(param_1 + 0x70) + 0x18))
                (*(int **)(param_1 + 0x70),0,0,0x100,local_400);
      (**(code **)(*DAT_0044a7cc + 0x7c))(DAT_0044a7cc,*(undefined4 *)(param_1 + 0x70));
      FUN_00423a50(1);
      iVar6 = iVar6 + 1;
    } while (iVar6 < 0x41);
    DAT_0044a7c4 = '\x01';
  }
  return;
}

