// rea decompile_all
// name: FUN_00423b40
// address: 0x423b40
// body: available
// range: 0x423b40-0x423ba5 inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


void __fastcall FUN_00423b40(LPVOID *param_1)

{
  HRESULT HVar1;
  int iVar2;
  undefined4 unaff_ESI;
  
  HVar1 = CoCreateInstance((IID *)&DAT_0043d890,(LPUNKNOWN)0x0,7,(IID *)&DAT_0043d8a0,param_1);
  if (HVar1 != 0) {
    FUN_0041e4b0(s_Create_Draw_failed__004466d0);
  }
  iVar2 = (**(code **)(*(int *)*param_1 + 0x48))(*param_1,0);
  if (iVar2 != 0) {
    FUN_0041e4b0(s_Initialize_Draw_failed_004466b8);
  }
  iVar2 = (**(code **)(*(int *)*param_1 + 0x50))(*param_1,unaff_ESI,0x11);
  if (iVar2 != 0) {
    FUN_0041e4b0(s_SetCooperativeLevel___failed__00446698);
  }
  return;
}

