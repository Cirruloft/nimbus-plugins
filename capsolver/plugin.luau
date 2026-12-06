-- CapSolver: all steps come from the shared captchatask library.

local service = library("captchatask").service({
	api = "https://api.capsolver.com",
	name = "CapSolver",
	-- The task type for each captcha kind Nimbus names.
	tasks = {
		recaptcha_v2 = "ReCaptchaV2TaskProxyLess",
		turnstile = "AntiTurnstileTaskProxyLess",
	},
})

login, solve = service.login, service.solve
