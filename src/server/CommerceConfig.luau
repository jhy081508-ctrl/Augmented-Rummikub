-- Repeatable developer products belong to this experience only. Keep old
-- IDs here for unsettled purchases, even if the product is taken off sale.
return {
	coinUniverseId = 10794615895,
	coinProducts = {
		[3756640871] = 50,
		[3756640956] = 100,
		[3756640959] = 200,
		[3756640968] = 300,
		[3756640973] = 400,
		[3756640981] = 500,
		[3756640990] = 1000,
	},

	-- The older one-time collection passes are independent and stay disabled.
	salesEnabled = false,
	passes = { harbor = 0, bloom = 0, space = 0, court = 0, candy = 0, dawn = 0 },
	-- Only evaluated in private/reserved servers. E.g. [12345678] = true.
	admins = {},
	-- Beta coupon operators. The user-owned place creator is implicit.
	-- On a group-owned place, add trusted individual UserIds here.
	promoAdmins = {},
}
