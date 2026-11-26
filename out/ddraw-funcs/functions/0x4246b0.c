// rea decompile_all
// name: FUN_004246b0
// address: 0x4246b0
// body: available
// range: 0x4246b0-0x4247f6 inclusive
// non_contiguous: false
// provider: Ghidra 12.1.4 (ghidra)
// analysis_profile: 1ad7ec09347990557f879dc529c983764efb95edfe7ced49981acc79ebd3208e
// limitations: The session serves operations only after Ghidra reports default auto-analysis complete; incomplete analysis does not expose partial results.; The imported Program and temporary project are ephemeral and deleted on close. Annotation operations edit session database metadata; original executable bytes are never written.; Cancelling an active Ghidra request terminates its ephemeral database and discards session annotations. The selected target remains open; the next provider query imports the original artifact again.; Default-space addresses use lowercase 0x-prefixed hexadecimal; other address spaces use <percent-encoded-space>:0x<hex>.; Windows Ghidra P0 accepts native x86, x86-64, ARMNT (Thumb-2) and ARM64 PE applications and DLLs, and explicitly selected raw 6502 images; managed, hostile, sensitive, and mutable-path targets are unsupported.; The Windows bridge uses authenticated IPv4 loopback because Node path-based IPC does not expose Java AF_UNIX sockets; the endpoint file contains no bearer token.; Windows sessions require the matching packaged Windows x64 native addon, local NTFS targets and runtimes, and Windows 10 or later. Native handles enforce path admission, private DACLs, and Job Object ownership automatically.; Pseudocode is Ghidra decompiler output, not original source and not text-equivalent to Hopper output.; External functions and functions without an analyzable body return null; other decompiler failures remain explicit.
// pseudocode: provider-specific; not original source


undefined4 * __cdecl
FUN_004246b0(LPSTR param_1,undefined4 *param_2,undefined4 *param_3,LPMMCKINFO param_4)

{
  LPMMCKINFO pmmckiParent;
  short sVar1;
  HMMIO hmmio;
  undefined4 *puVar2;
  LONG LVar3;
  undefined4 local_24;
  undefined4 local_20;
  undefined4 local_1c;
  undefined4 local_18;
  _MMCKINFO local_14;
  
  hmmio = mmioOpenA(param_1,(LPMMIOINFO)0x0,0x10000);
  pmmckiParent = param_4;
  if (hmmio == (HMMIO)0x0) {
    *param_2 = 0;
    return param_2;
  }
  puVar2 = (undefined4 *)mmioDescend(hmmio,param_4,(MMCKINFO *)0x0,0);
  if (((puVar2 == (undefined4 *)0x0) && (pmmckiParent->ckid == 0x46464952)) &&
     (pmmckiParent->fccType == 0x45564157)) {
    local_14.ckid = 0x20746d66;
    puVar2 = (undefined4 *)mmioDescend(hmmio,&local_14,pmmckiParent,0x10);
    if (((puVar2 == (undefined4 *)0x0) && (0xf < local_14.cksize)) &&
       (LVar3 = mmioRead(hmmio,(HPSTR)&local_24,0x10), LVar3 == 0x10)) {
      if ((short)local_24 == 1) {
        param_1 = (LPSTR)0x0;
      }
      else {
        LVar3 = mmioRead(hmmio,(HPSTR)&param_1,2);
        if (LVar3 != 2) goto LAB_004247ba;
      }
      sVar1 = (short)param_1;
      *param_3 = local_24;
      *(short *)(param_3 + 4) = sVar1;
      param_3[1] = local_20;
      param_3[2] = local_1c;
      param_3[3] = local_18;
      if (sVar1 != 0) {
        LVar3 = mmioRead(hmmio,(HPSTR)((int)param_3 + 0x12),(int)sVar1);
        if (LVar3 != (short)param_1) goto LAB_004247ba;
      }
      puVar2 = (undefined4 *)mmioAscend(hmmio,&local_14,0);
      if (puVar2 == (undefined4 *)0x0) {
        *param_2 = hmmio;
        return (undefined4 *)0x0;
      }
    }
  }
LAB_004247ba:
  mmioClose(hmmio,0);
  *param_2 = 0;
  return puVar2;
}

