class Actor {
  Actor({
    required this.name,
    required this.stat,
  });

  late String name;
  late Stat stat;
}

class Stat {
  Stat({
    required this.hp,
    required this.attack,
    required this.defense,
    required this.defenseRate,
    required this.criticalRate,
    required this.dodgeRate,
  });

  late double hp, attack, defense;
  late double defenseRate, criticalRate, dodgeRate;
}
