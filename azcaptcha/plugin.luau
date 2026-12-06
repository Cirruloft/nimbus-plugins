-- AZcaptcha: all steps come from the shared captchatask library.

local service = library("captchatask").service({
	api = "https://azcaptcha.com",
	name = "AZcaptcha",
	-- The task type for each captcha kind Nimbus names.
	tasks = {
		recaptcha_v2 = "NoCaptchaTaskProxyless",
		turnstile = "TurnstileTaskProxyless",
	},
})

login, solve = service.login, service.solve
