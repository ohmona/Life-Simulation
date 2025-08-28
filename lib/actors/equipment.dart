import 'package:flutter_project/util/names.dart';
import 'package:flutter_project/util/random.dart';

class Equipment {
  Equipment({
    required this.name,
    required this.hpBoost,
    required this.attackBoost,
    required this.defenseBoost,
    required this.defenseRateBoost,
    required this.criticalRateBoost,
    required this.dodgeRateBoost,
  });

  String name;
  double hpBoost;
  double attackBoost;
  double defenseBoost;
  double defenseRateBoost;
  double criticalRateBoost;
  double dodgeRateBoost;

  factory Equipment.luckyBoxEquipment() {

    double hpBoost = 0;
    double attackBoost = 0;
    double defenseBoost = 0;
    double defenseRateBoost = 0;
    double criticalRateBoost = 0;
    double dodgeRateBoost = 0;

    for(int i = 0; i < 3; i++) {
      int rand = randomInt(1, 6);
      switch(rand) {
        case 1:
          hpBoost += randomWithExpectation(0.3) * 100;
          break;
        case 2:
          attackBoost += randomWithExpectation(0.3) * 15;
          break;
        case 3:
          defenseBoost += randomWithExpectation(0.3) * 15;
          break;
        case 4:
          defenseRateBoost += randomWithExpectation(0.10);
          break;
        case 5:
          criticalRateBoost += randomWithExpectation(0.05);
          break;
        case 6:
          dodgeRateBoost += randomWithExpectation(0.05);
          break;
        default:
          break;
      }
    }

    return Equipment(
      name: generateItemName(),
      hpBoost: hpBoost,
      attackBoost: attackBoost,
      defenseBoost: defenseBoost,
      defenseRateBoost: defenseRateBoost,
      criticalRateBoost: criticalRateBoost,
      dodgeRateBoost: dodgeRateBoost,
    );
  }

  printData() {
    print(name);
    print(hpBoost);
    print(attackBoost);
    print(defenseBoost);
    print(defenseRateBoost);
    print(criticalRateBoost);
    print(dodgeRateBoost);
  }
}
