// rea decompile_all
// name: FUN_00423d70
// address: 0x423d70
// body: available
// range: 0x423d70-0x423df8 inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void __thiscall FUN_00423d70(void *this,int param_1)

{
  int *piVar1;
  int *piVar2;
  undefined1 *puVar3;
  undefined1 *puVar4;
  int iVar5;
  
  FUN_00424620((int)this);
  piVar2 = *(int **)((int)this + 0x70);
  piVar1 = (int *)((int)this + 0x70);
  if (piVar2 != (int *)0x0) {
    (**(code **)(*piVar2 + 8))(piVar2);
    *piVar1 = 0;
  }
  puVar3 = (undefined1 *)((int)this + 0x475);
  iVar5 = 0x100;
  puVar4 = (undefined1 *)(param_1 + 2);
  do {
    puVar3[-1] = puVar4[-2];
    *puVar3 = puVar4[-1];
    puVar3[1] = *puVar4;
    puVar3[2] = 0;
    puVar3 = puVar3 + 4;
    iVar5 = iVar5 + -1;
    puVar4 = puVar4 + 3;
  } while (iVar5 != 0);
  iVar5 = (**(code **)(**(int **)this + 0x14))(*(int **)this,0x44,(int)this + 0x474,piVar1,0);
  if (iVar5 == 0) {
    if (*piVar1 != 0) {
      (**(code **)(*DAT_0044a7cc + 0x7c))(DAT_0044a7cc,*piVar1);
    }
    DAT_0044a7c4 = 0;
  }
  return;
}

