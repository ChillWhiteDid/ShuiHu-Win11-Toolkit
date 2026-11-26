// rea decompile_all
// name: FUN_004243e0
// address: 0x4243e0
// body: available
// range: 0x4243e0-0x424492 inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void __thiscall
FUN_004243e0(void *this,short param_1,undefined4 param_2,undefined4 param_3,uint param_4,int param_5
            )

{
  int *piVar1;
  int iVar2;
  int unaff_EBP;
  undefined4 *unaff_ESI;
  short unaff_retaddr;
  short sStack_14;
  
  piVar1 = DAT_0044a7cc;
  iVar2 = (**(code **)(*DAT_0044a7cc + 0x60))();
  if (iVar2 != 0) {
    (**(code **)(*DAT_0044a7cc + 0x6c))(DAT_0044a7cc);
  }
  FUN_004206c0(&DAT_00448900,unaff_retaddr,param_1,(short)param_4,(short)param_5);
  iVar2 = (**(code **)(*DAT_0044a7cc + 100))(DAT_0044a7cc,0,(int)this + 4,0x10,0);
  if (iVar2 == 0) {
    sStack_14 = (short)piVar1;
    FUN_00424945(unaff_ESI,unaff_EBP,
                 (undefined4 *)
                 ((int)param_1 * (int)DAT_0044a7d0 + *(int *)((int)this + 0x28) + (int)sStack_14),
                 (int)DAT_0044a7d0,param_4,param_5);
    (**(code **)(*DAT_0044a7cc + 0x80))(DAT_0044a7cc,0);
    if (unaff_EBP != 0) {
      FUN_00420600(0x448900);
    }
  }
  return;
}

