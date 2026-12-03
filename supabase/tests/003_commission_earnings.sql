-- commission and rider earnings (rules-v1 section 3, Q11-Q13)
select t_assert(calc_commission(3750, 20) = 750, 'commission 20% of 3750 = 750');
select t_assert(calc_rider_earning(3750, 20) = 3000, 'rider earns 3750 - 750 = 3000');
-- half-up rounding on other money: 2501 x 25% = 625.25 -> 625; 2503 x 25% = 625.75 -> 626
select t_assert(calc_commission(2501, 25) = 625, 'commission rounds half up (down case)');
select t_assert(calc_commission(2503, 25) = 626, 'commission rounds half up (up case)');
select t_assert(round_half_up(2.5) = 3 and round_half_up(2.4) = 2, 'round_half_up');
