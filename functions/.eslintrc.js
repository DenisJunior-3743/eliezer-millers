module.exports = {
	env: {
		es6: true,
		node: true,
	},
	parserOptions: {
		"ecmaVersion": 2018,
	},
	extends: [
		"eslint:recommended",
		"google",
	],
	rules: {
		"no-restricted-globals": ["error", "name", "length"],
		"prefer-arrow-callback": "error",
		"quotes": ["error", "double", {"allowTemplateLiterals": true}],
		"indent": ["error", "tab"],
		"no-tabs": "off",
		"max-len": ["error", {"code": 120, "ignoreStrings": true, "ignoreTemplateLiterals": true}],
		"require-jsdoc": "off",
	},
	overrides: [
		{
			files: ["**/*.spec.*"],
			env: {
				mocha: true,
			},
			rules: {},
		},
	],
	globals: {},
};
