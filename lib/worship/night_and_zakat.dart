/// The last third of the night, from Maghrib to the next Fajr.
class NightThirds {
  const NightThirds(this.maghrib, this.fajr);

  final DateTime maghrib;

  /// The Fajr that ends the night.
  final DateTime fajr;

  Duration get length => fajr.difference(maghrib);

  /// The night in thirds: the last begins here.
  DateTime get lastThirdStart => maghrib.add(Duration(microseconds: length.inMicroseconds * 2 ~/ 3));

  DateTime get middle => maghrib.add(Duration(microseconds: length.inMicroseconds ~/ 2));

  /// Whether [now] is within the last third.
  bool inLastThird(DateTime now) => !now.isBefore(lastThirdStart) && now.isBefore(fajr);
}

/// Zakat on money, gold or what is traded: nothing below [nisab], else
/// [rate] of the whole. The nisab and the rate are the reader's own to
/// give (the app does not decide a ruling); the usual rate is 2.5 percent.
double zakatDue({required double wealth, required double nisab, double rate = 2.5}) {
  if (wealth <= 0 || nisab <= 0 || wealth < nisab) return 0;
  return wealth * rate / 100;
}

/// Zakat al-fitr for [persons], at [pricePerSa] for the measure the reader
/// gives (the price of one portion in their place and kind of food).
double zakatAlFitr({required int persons, required double pricePerSa}) =>
    persons <= 0 || pricePerSa <= 0 ? 0 : persons * pricePerSa;

/// What feeding a poor person for each of [days] missed days comes to at
/// [mealPrice] (the reader's own figure; whether and how it applies to them
/// is for their scholar).
double fidyaTotal({required int days, required double mealPrice}) =>
    days <= 0 || mealPrice <= 0 ? 0 : days * mealPrice;
