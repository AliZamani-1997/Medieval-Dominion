# resources/military/roles

One `SoldierRoleDefinition` per role (Soldier System §11). Roles are flexible assignments, not fixed classes.

## Contents

- `role_infantry.tres` — melee weapon, general training 1.
- `role_archer.tres` — ranged weapon, general training 1 + equipment handling 1.
- `role_sentinel.tres` — shield + body armour, general training 1 + discipline training 1.
- `role_scout.tres` — physical conditioning 1, no required equipment.
- `role_quartermaster.tres` — logistics support 1, no required equipment.
- `role_leader.tres` — professional only, leadership 2 + general training 2, melee weapon.

## Conventions

- `required_equipment` maps slot -> accepted capability tags (any one matches); `min_readiness` compares the 0..100 readiness score.
- Eligibility reports every missing requirement; it never assigns a role by itself.
