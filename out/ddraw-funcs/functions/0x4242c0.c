// rea decompile_all
// name: FUN_004242c0
// address: 0x4242c0
// body: available
// range: 0x4242c0-0x4243df inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void FUN_004242c0(void)

{
  bool bVar1;
  undefined3 extraout_var;
  undefined3 extraout_var_00;
  uint uVar2;
  undefined **local_6c;
  undefined *local_68 [23];
  void *pvStack_c;
  undefined1 *puStack_8;
  undefined4 local_4;
  
  local_4 = 0xffffffff;
  puStack_8 = &LAB_0043a3ff;
  pvStack_c = ExceptionList;
  local_68[0] = &DAT_0043b518;
  ExceptionList = &pvStack_c;
  FUN_0042d63e(local_68 + 3);
  local_4 = 0;
  FUN_0042e26a();
  local_6c = &PTR_FUN_0043b508;
  *(undefined ***)((int)local_68 + *(int *)(local_68[0] + 4)) = &PTR_LAB_0043b504;
  local_4 = 1;
  DAT_0044a7c8 = FUN_00432751(0x10000);
  FUN_0041d4f0(&local_6c,s_data_default_tbl_004466fc);
  bVar1 = FUN_0041d7f0((int)&local_6c);
  if (CONCAT31(extraout_var,bVar1) != 0) {
    FUN_0041d6b0(&local_6c,DAT_0044a7c8,0x10000);
    bVar1 = FUN_0041d7f0((int)&local_6c);
    if (CONCAT31(extraout_var_00,bVar1) == 0) {
      uVar2 = -(uint)(&stack0x00000000 != (undefined1 *)0x6c) & (uint)local_68;
      goto LAB_004243c0;
    }
    FUN_0042e455((int *)local_68);
  }
  uVar2 = -(uint)(&stack0x00000000 != (undefined1 *)0x6c) & (uint)local_68;
LAB_004243c0:
  local_4 = 0xffffffff;
  local_6c = &PTR_LAB_0043b4f4;
  FUN_0042e3d2(uVar2 + 0xc);
  FUN_0042d6b8(local_68 + 3);
  ExceptionList = pvStack_c;
  return;
}

