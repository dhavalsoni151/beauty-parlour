/// The steps that take a new parlour to its first bill, in order. The name of
/// the current one is stored, so the set-up goes on after the app is closed.
enum SetupStep {
  welcome,
  details,
  look,
  payments,
  safety,
  services;

  /// Stored once the set-up is finished.
  static const done = 'done';

  SetupStep? get next => index + 1 < values.length ? values[index + 1] : null;
  SetupStep? get previous => index > 0 ? values[index - 1] : null;
}
