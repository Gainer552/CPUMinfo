CPUMinfo

CPUMinfo is a zero-dependency Linux utility designed to extract, correlate,
and preserve all CPU microcode–relevant information that is technologically
observable from a running Linux system using only kernel-exposed interfaces.

The project is intentionally minimal, auditable, and defensive in nature.

Overview

CPUMinfo collects and correlates authoritative, kernel-visible CPU state
to help operators, defenders, and auditors answer a critical question:

    “Is the CPU running the microcode and mitigation state that the kernel
     believes it is running?”

Rather than relying on optional userland tools, CPUMinfo derives its output
directly from:

- /proc
- /sys
- kernel boot logs.
- firmware-exposed DMI data.
- on-disk firmware presence.

This design ensures that the report reflects the kernel’s adjudicated view
of the CPU, which is the highest-trust view available to software.


Key Properties

• Zero external dependencies beyond a standard Linux userspace.
• Works on Arch Linux and all major distributions.
• Safe to run as root or non-root (best-effort elevation only).
• Produces a human-readable, color-coded terminal report.
• Saves an immutable plain-text report to disk.
• Explicitly documents what cannot be observed without extra tooling.
• Suitable for incident response, auditing, and baseline capture.


What CPUMinfo Collects

CPUMinfo gathers all CPU microcode–related information that is observable
without additional tools, including:

1. CPU vendor and identity
   - Vendor ID.
   - Family, model, stepping.
   - Core and thread topology.
   - Feature flags as exposed by the kernel.

2. Loaded microcode state
   - Microcode revision from /proc/cpuinfo.
   - Per-core microcode version from sysfs (when available).
   - Core-to-core consistency checks.

3. Microcode load history
   - Early boot microcode messages.
   - Kernel evaluation of microcode age and validity.
   - Time-stamped boot logs (dmesg / journal if present).

4. Security mitigation gating
   - CPU vulnerability status as determined by the kernel.
   - Identification of mitigations disabled due to missing or old microcode.
   - Explicit reporting of “no microcode” conditions.

5. Firmware and platform context
   - BIOS vendor, version, and date.
   - Board and product identifiers.
   - Platform fingerprinting via DMI sysfs.

6. Firmware presence on disk
   - Enumeration of microcode-related firmware files.
   - Detection of vendor microcode directories.
   - Timestamp and size metadata for firmware artifacts.

7. Early microcode configuration hints
   - Kernel configuration flags (if /proc/config.gz is available).
   - Sysfs indicators related to microcode handling.
   - Initrd presence and best-effort string inspection.

8. Kernel and OS context
   - Kernel version and build.
   - CPU topology as seen by the kernel.
   - Uniformity of reported CPU state.


What CPUMinfo Does NOT Do

CPUMinfo intentionally does not attempt to:

- Read MSRs (rdmsr).
- Execute CPUID instructions directly.
- Collect performance counters (perf).
- Modify firmware or microcode.
- Attribute firmware files to packages.
- Perform behavioral timing analysis.

These capabilities require additional tooling and privileges and are
explicitly outside the scope of a zero-dependency baseline.

When such data is not available, CPUMinfo clearly marks it as “N/A” and
documents the limitation rather than guessing.

Security and Blue-Team Use Cases

CPUMinfo is useful in defensive and investigative contexts, including:

• Verifying that microcode updates were applied successfully.
• Detecting microcode downgrade or load failures.
• Identifying mitigation gating due to missing microcode.
• Spotting core-to-core inconsistencies.
• Establishing forensic baselines for later comparison.
• Supporting incident response in severely limited environments.
• Auditing systems where tooling trust is limited.

While CPUMinfo cannot detect a perfectly implemented hardware implant,
it can surface kernel-visible contradictions, trust failures, and
misconfigurations that warrant escalation.


Output and Immutability

Each run produces:

- A color-coded terminal report for interactive analysis.
- A plain-text report saved in the current directory.
- A best-effort attempt to mark the report immutable using chattr +i.

The immutable report design supports evidence preservation and audit trails.


Limitations

CPUMinfo reports only what the Linux kernel itself can observe and verify.
If the CPU or firmware behaves maliciously while perfectly emulating vendor
behavior, no software-only tool can reliably detect it.

CPUMinfo should be viewed as an integrity and consistency checker,
not a proof of hardware trust.

Legal Disclaimer

CPUMinfo is provided for informational, defensive, and research purposes only.

This software does not guarantee the detection of malicious hardware,
firmware, microcode, or high-level compromises. No claims are made
regarding completeness, fitness for a particular purpose, or suitability
for regulatory compliance.

The authors and distributors of CPUMinfo assume no liability for any damages,
losses, or security incidents arising from the use or misuse of this tool.

By using CPUMinfo, you acknowledge that hardware-level security assurance
cannot be achieved through software inspection alone and that any conclusions
drawn from its output must be evaluated within a broader security and risk
management framework.