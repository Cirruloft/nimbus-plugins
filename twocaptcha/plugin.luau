-- 2Captcha: all steps come from the shared captchatask library.

local service = library("captchatask").service({
	api = "https://api.2captcha.com",
	name = "2Captcha",
	-- The task type for each captcha kind Nimbus names.
	tasks = {
		recaptcha_v2 = "RecaptchaV2TaskProxyless",
		turnstile = "TurnstileTaskProxyless",
	},
})

login, solve = service.login, service.solve
