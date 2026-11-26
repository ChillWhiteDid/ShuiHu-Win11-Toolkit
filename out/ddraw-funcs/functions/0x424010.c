// rea decompile_all
// name: FUN_00424010
// address: 0x424010
// body: available
// range: 0x424010-0x4240f4 inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void __thiscall FUN_00424010(void *this,byte *param_1)

{
  byte bVar1;
  int iVar2;
  byte *pbVar3;
  byte *pbVar4;
  int iVar5;
  char *pcVar6;
  int iVar7;
  char local_400 [1024];
  
  if ((DAT_0044a7c4 == '\0') && (*(int *)((int)this + 0x70) != 0)) {
    iVar7 = 0;
    do {
      iVar5 = 0x100;
      pbVar4 = param_1;
      pcVar6 = local_400 + 2;
      do {
        bVar1 = *pbVar4;
        pcVar6[1] = '\0';
        iVar2 = (uint)bVar1 * iVar7;
        pcVar6[-2] = bVar1 - (char)((int)(iVar2 + (iVar2 >> 0x1f & 0x3fU)) >> 6);
        iVar2 = (uint)pbVar4[1] * iVar7;
        pbVar3 = pbVar4 + 2;
        pcVar6[-1] = pbVar4[1] - (char)((int)(iVar2 + (iVar2 >> 0x1f & 0x3fU)) >> 6);
        iVar2 = (uint)*pbVar3 * iVar7;
        pbVar4 = pbVar4 + 3;
        *pcVar6 = *pbVar3 - (char)((int)(iVar2 + (iVar2 >> 0x1f & 0x3fU)) >> 6);
        iVar5 = iVar5 + -1;
        pcVar6 = pcVar6 + 4;
      } while (iVar5 != 0);
      (**(code **)(**(int **)((int)this + 0x70) + 0x18))
                (*(int **)((int)this + 0x70),0,0,0x100,local_400);
      (**(code **)(*DAT_0044a7cc + 0x7c))(DAT_0044a7cc,*(undefined4 *)((int)this + 0x70));
      FUN_00423a50(1);
      iVar7 = iVar7 + 1;
    } while (iVar7 < 0x41);
    DAT_0044a7c4 = '\x01';
  }
  return;
}

