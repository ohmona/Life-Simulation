import 'dart:math';

final Random _random = Random();

/// Returns true with the given probability (0.0 to 1.0).
bool chance(double probability) {
  if (probability <= 0.0) return false;
  if (probability >= 1.0) return true;
  return _random.nextDouble() < probability;
}

/// Generate a Gamma-distributed random number using Marsaglia-Tsang method
double _gamma(double shape) {
  if (shape < 1.0) {
    // Use Johnk's generator for 0 < shape < 1
    while (true) {
      double u = _random.nextDouble();
      double b = (e + shape) / e;
      double p = b * u;
      double x;
      if (p <= 1) {
        x = pow(p, 1.0 / shape).toDouble();
      } else {
        x = -log((b - p) / shape);
      }
      double u2 = _random.nextDouble();
      if (p > 1) {
        if (u2 <= pow(x, shape - 1)) return x;
      } else {
        if (u2 <= exp(-x)) return x;
      }
    }
  } else {
    // Marsaglia-Tsang for shape >= 1
    double d = shape - 1.0 / 3.0;
    double c = 1.0 / sqrt(9.0 * d);
    while (true) {
      double x, v;
      do {
        x = _random.nextGaussian(); // needs helper
        v = 1 + c * x;
      } while (v <= 0);
      v = v * v * v;
      double u = _random.nextDouble();
      if (u < 1 - 0.0331 * x * x * x * x) return d * v;
      if (log(u) < 0.5 * x * x + d * (1 - v + log(v))) return d * v;
    }
  }
}

/// Generate a Beta-distributed random number with given alpha, beta
double beta(double alpha, double beta) {
  double x = _gamma(alpha);
  double y = _gamma(beta);
  return x / (x + y);
}

/// Returns a random number in [0, 1] with given expectation (mean).
/// `mean` must be in (0, 1). `k` controls variance (higher k = tighter).
double randomWithExpectation(double mean, {double k = 10.0}) {
  double alpha = mean * k;
  double betaParam = (1 - mean) * k;
  return beta(alpha, betaParam);
}

extension GaussianRandom on Random {
  double nextGaussian() {
    double u1 = nextDouble();
    double u2 = nextDouble();
    return sqrt(-2.0 * log(u1)) * cos(2 * pi * u2);
  }
}

/// Returns a random integer between [min] and [max], inclusive.
int randomInt(int min, int max) {
  if (min > max) throw ArgumentError('min should be <= max');
  return min + _random.nextInt(max - min + 1);
}

/// Returns a random value from [values] according to the given [weights].
/// [weights] must be the same length as [values] and sum to > 0.
/// Probabilities will be normalized automatically.
T weightedChoice<T>(List<T> values, List<double> weights) {
  if (values.length != weights.length) {
    throw ArgumentError('Values and weights must have same length');
  }
  if (values.isEmpty) {
    throw ArgumentError('Values cannot be empty');
  }

  double totalWeight = weights.reduce((a, b) => a + b);
  double r = _random.nextDouble() * totalWeight;

  double cumulative = 0;
  for (int i = 0; i < values.length; i++) {
    cumulative += weights[i];
    if (r < cumulative) {
      return values[i];
    }
  }

  // Should never reach here if weights > 0
  return values.last;
}