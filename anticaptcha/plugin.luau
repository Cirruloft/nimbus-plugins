-- Anti-Captcha: all steps come from the shared captchatask library.

local service = library("captchatask").service({
	api = "https://api.anti-captcha.com",
	name = "Anti-Captcha",
	-- The task type for each captcha kind Nimbus names.
	tasks = {
		recaptcha_v2 = "RecaptchaV2TaskProxyless",
		turnstile = "TurnstileTaskProxyless",
	},
})

login, solve = service.login, service.solve
