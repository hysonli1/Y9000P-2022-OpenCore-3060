/*
 * SSDT-PEG1-WAKE.dsl (v2)
 *
 * Y9000P 2022 (BIOS Hybrid Mode):
 * 1. macOS ACPICA (20160930) skips module-level StoreOp (0x70) statements in
 *    SSDT-11.aml (offsets 0x1972..0x19A8), leaving \_SB.PC00.PEG1.{RSTG,PWRG,WAKG}
 *    zeroed instead of {DG2R,DGR2}, {DG2P,DGP2}, P1WP.
 * 2. Hybrid-mode SSDT-12 already defines \_SB.PC00.PEG1.PEGP._INI, so we attach
 *    our Darwin-only _INI to a dedicated \_SB.PGWK device that executes after
 *    PC00/PEG1/PEGP _INI and before IOPCIFamily enumerates PCI.
 * 3. In Discrete mode (PSTA()==1 && LASX==1) and non-Darwin OSes, hardware
 *    power/link registers are left untouched.
 */
DefinitionBlock ("", "SSDT", 2, "Y9KP", "PEG1WAKE", 0x00002000)
{
    External (_SB_, DeviceObj)
    External (_SB_.PC00.PEG1, DeviceObj)
    External (_SB_.PC00.PEG1.PRES, MethodObj)
    External (_SB_.PC00.PEG1.PSTA, MethodObj)
    External (_SB_.PC00.PEG1.PXP_, PowerResObj)
    External (_SB_.PC00.PEG1.PXP_._ON_, MethodObj)
    External (_SB_.PC00.PEG1.PON_, MethodObj)
    External (_SB_.PC00.PEG1.L23D, MethodObj)
    External (_SB_.PC00.PEG1.RSTG, PkgObj)
    External (_SB_.PC00.PEG1.PWRG, PkgObj)
    External (_SB_.PC00.PEG1.WAKG, IntObj)
    External (_SB_.PC00.PEG1.LASX, FieldUnitObj)
    External (_SB_.PC00.PEG1.LDIS, FieldUnitObj)
    External (_SB_.PC00.PEG1.D3HT, FieldUnitObj)
    External (_SB_.PC00.PEG1.CMDR, FieldUnitObj)
    External (_SB_.PC00.PEG1.CEDR, FieldUnitObj)
    External (DG2R, FieldUnitObj)
    External (DGR2, FieldUnitObj)
    External (DG2P, FieldUnitObj)
    External (DGP2, FieldUnitObj)
    External (P1WP, FieldUnitObj)

    Scope (\_SB)
    {
        Device (PGWK)
        {
            Name (_HID, "Y9KP0001")
            Method (_STA, 0, NotSerialized)
            {
                If (_OSI ("Darwin"))
                {
                    Return (0x0B)
                }

                Return (Zero)
            }

            Method (_INI, 0, Serialized)
            {
                If (_OSI ("Darwin"))
                {
                    // 0. Repair SSDT-11 module-level StoreOp (0x70) skipped by macOS ACPICA
                    If ((CondRefOf (\_SB.PC00.PEG1.RSTG) && CondRefOf (\DG2R) && CondRefOf (\DGR2)))
                    {
                        If ((\DG2R != Zero))
                        {
                            \_SB.PC00.PEG1.RSTG [Zero] = \DG2R
                            \_SB.PC00.PEG1.RSTG [One] = \DGR2
                        }
                    }

                    If ((CondRefOf (\_SB.PC00.PEG1.PWRG) && CondRefOf (\DG2P) && CondRefOf (\DGP2)))
                    {
                        If ((\DG2P != Zero))
                        {
                            \_SB.PC00.PEG1.PWRG [Zero] = \DG2P
                            \_SB.PC00.PEG1.PWRG [One] = \DGP2
                        }
                    }

                    If ((CondRefOf (\_SB.PC00.PEG1.WAKG) && CondRefOf (\P1WP)))
                    {
                        If ((\P1WP != Zero))
                        {
                            \_SB.PC00.PEG1.WAKG = \P1WP
                        }
                    }

                    If (CondRefOf (\_SB.PC00.PEG1.PRES))
                    {
                        If (\_SB.PC00.PEG1.PRES ())
                        {
                            Local1 = Zero
                            If (CondRefOf (\_SB.PC00.PEG1.PSTA))
                            {
                                If ((\_SB.PC00.PEG1.PSTA () == Zero))
                                {
                                    Local1 = One
                                }
                            }

                            If (CondRefOf (\_SB.PC00.PEG1.LASX))
                            {
                                If ((\_SB.PC00.PEG1.LASX == Zero))
                                {
                                    Local1 = One
                                }
                            }

                            If ((Local1 == One))
                            {
                                // 1. Prefer Lenovo's official PEG1 PowerResource _ON path
                                If (CondRefOf (\_SB.PC00.PEG1.PXP._ON))
                                {
                                    \_SB.PC00.PEG1.PXP._ON ()
                                }

                                // 2. Fallback power-on ONLY if PSTA() is still 0 (e.g., REJF/GPRS gate)
                                If (CondRefOf (\_SB.PC00.PEG1.PSTA))
                                {
                                    If ((\_SB.PC00.PEG1.PSTA () == Zero))
                                    {
                                        If (CondRefOf (\_SB.PC00.PEG1.PON))
                                        {
                                            \_SB.PC00.PEG1.PON ()
                                        }
                                    }
                                }

                                // 3. Ensure link is not disabled and root port is in D0 with decode enabled
                                If (CondRefOf (\_SB.PC00.PEG1.LDIS))
                                {
                                    If ((\_SB.PC00.PEG1.LDIS == One))
                                    {
                                        \_SB.PC00.PEG1.LDIS = Zero
                                    }
                                }

                                If (CondRefOf (\_SB.PC00.PEG1.LASX))
                                {
                                    If ((\_SB.PC00.PEG1.LASX == Zero))
                                    {
                                        If (CondRefOf (\_SB.PC00.PEG1.L23D))
                                        {
                                            \_SB.PC00.PEG1.L23D ()
                                        }
                                    }
                                }

                                If (CondRefOf (\_SB.PC00.PEG1.D3HT))
                                {
                                    \_SB.PC00.PEG1.D3HT = Zero
                                }

                                If (CondRefOf (\_SB.PC00.PEG1.CMDR))
                                {
                                    \_SB.PC00.PEG1.CMDR |= 0x07
                                }

                                If (CondRefOf (\_SB.PC00.PEG1.CEDR))
                                {
                                    \_SB.PC00.PEG1.CEDR = One
                                }

                                // 4. Poll Data Link Layer Link Active (LASX == 1) up to 250 ms
                                If (CondRefOf (\_SB.PC00.PEG1.LASX))
                                {
                                    Local0 = Zero
                                    While (((\_SB.PC00.PEG1.LASX == Zero) && (Local0 < 0x19)))
                                    {
                                        Sleep (0x0A)
                                        Local0++
                                    }
                                }

                                // 5. Brief settle for downstream PCIe config space readiness
                                Sleep (0x32)
                            }
                        }
                    }
                }
            }
        }
    }
}
