-- CapMonster Cloud: all steps come from the shared captchatask library.

local service = library("captchatask").service({
	api = "https://api.capmonster.cloud",
	name = "CapMonster Cloud",
	-- The task type for each captcha kind Nimbus names.
	tasks = {
		recaptcha_v2 = "RecaptchaV2TaskProxyless",
		hcaptcha = "HCaptchaTaskProxyless",
		turnstile = "TurnstileTaskProxyless",
	},
})

login, solve = service.login, service.solve
