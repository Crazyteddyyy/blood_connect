class EligibilityCheck {
  final bool bloodTypeMatch;
  final bool cooldownPassed;
  final bool ageEligible;
  final String? cooldownFailReason; // e.g. "Last donation: 3 days ago. Eligible again on 28 Nov 2026."

  const EligibilityCheck({
    required this.bloodTypeMatch,
    required this.cooldownPassed,
    required this.ageEligible,
    this.cooldownFailReason,
  });

  bool get isEligible => bloodTypeMatch && cooldownPassed && ageEligible;

  /// Mock — eligible donor.
  static const EligibilityCheck eligible = EligibilityCheck(
    bloodTypeMatch: true,
    cooldownPassed: true,
    ageEligible: true,
  );

  /// Mock — ineligible donor (failed cooldown).
  static const EligibilityCheck ineligible = EligibilityCheck(
    bloodTypeMatch: true,
    cooldownPassed: false,
    ageEligible: true,
    cooldownFailReason:
        'Last donation: 3 days ago. Eligible again on 28 Nov 2026.',
  );
}
