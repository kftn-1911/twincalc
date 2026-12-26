/// Scientific constants (CODATA, March 2007) and metric conversions
/// (NIST SP 811, 1995), guide pages E-35 to E-38.
library;

import 'dec.dart';
import 'value.dart';

const List<String> _const = [
  '1.672621637e-27', '1.674927211e-27', '9.10938215e-31', '1.88353130e-28',
  '0.52917720859e-10', '6.62606896e-34', '5.05078324e-27', '927.400915e-26',
  '1.054571628e-34', '7.2973525376e-3', '2.8179402894e-15',
  '2.4263102175e-12', '2.675222099e8', '1.3214098446e-15',
  '1.3195908951e-15', '10973731.568527', '1.660538782e-27',
  '1.410606662e-26', '-928.476377e-26', '-0.96623641e-26',
  '-4.49044786e-26', '96485.3399', '1.602176487e-19', '6.02214179e23',
  '1.3806504e-23', '22.413996e-3', '8.314472', '299792458',
  '3.74177118e-16', '1.4387752e-2', '5.670400e-8', '8.85418781762039e-12',
  '1.25663706143592e-6', '2.067833667e-15', '9.80665', '7.7480917004e-5',
  '376.730313461771', '273.15', '6.67428e-11', '101325', //
];

final List<Num> kConstants = [
  for (final s in _const) Num(Dec.parse(s), Num.literal(Dec.parse(s)).x,
      Dec.parse(s).isInt ? K.integer : K.decimal)
];

/// Factors for the odd-numbered direction; the even one divides.
const List<String> _factors = [
  '2.54', '0.3048', '0.9144', '1.609344', '1852', '4046.856', '3.785412',
  '4.54609', '3.085678e13', '', '28.34952', '0.45359237', '101325',
  '133.3224', '0.7457', '98066.5', '9.80665', '6.894757', '', '', //
];

Num convert(int code, Num v) {
  final fwd = code.isOdd;
  Num lit(String s) => Num.literal(Dec.parse(s));
  final i = (code - 1) ~/ 2;
  if (i == 9) {
    // km/h and m/s
    return fwd ? v.divide(lit('3.6')) : v * lit('3.6');
  }
  if (i == 18) {
    return fwd
        ? (v - Num.i(32)).divide(lit('1.8'))
        : v * lit('1.8') + Num.i(32);
  }
  if (i == 19) {
    // J -> cal at 15 degrees Celsius
    return fwd ? v.divide(lit('4.1858')) : v * lit('4.1858');
  }
  final f = lit(_factors[i]);
  return fwd ? v * f : v.divide(f);
}
