/**
 * TextAnvilClient - call textanvil-cli.exe from ColdFusion through cfexecute.
 *
 * Works on Adobe ColdFusion 2016 and later and on Lucee. The text is written
 * to a temp file so quotes and line breaks never touch the command line, and
 * the --json envelope is used so success and failure are read from one
 * struct. cfexecute on ACF2016 does not expose the exit code, which is why
 * the envelope's "ok" key is the error channel here.
 *
 * Usage:
 *   anvil = new TextAnvilClient( exePath="C:\tools\TextAnvil\textanvil-cli.exe" );
 *   title  = anvil.transform( "THE BEST OF ME (LIVE)", "title" );
 *   key    = anvil.transform( "<p>Hi &amp; bye</p>", "striphtml,keystring" );
 */
component displayname="TextAnvilClient" output="false" hint="Wraps textanvil-cli.exe via cfexecute" {

	/**
	 * @exePath  Full path to textanvil-cli.exe
	 * @iniPath  Optional TextAnvil.ini to pin title-case word lists and the protect default
	 * @timeout  Seconds cfexecute waits for the process
	 */
	public any function init( required string exePath, string iniPath="", numeric timeout=30 ) {
		variables.exePath = arguments.exePath;
		variables.iniPath = arguments.iniPath;
		variables.timeout = arguments.timeout;
		if ( !fileExists( variables.exePath ) ) {
			throw( type="TextAnvil.Error", message="textanvil-cli.exe was not found", detail=variables.exePath );
		}
		return this;
	}

	/** Transform text; returns the result or throws TextAnvil.Error. */
	public string function transform( required string text, required string type ) {
		local.result = this.run( arguments.text, arguments.type );
		if ( !structKeyExists( local.result, "ok" ) || !local.result.ok ) {
			local.message = structKeyExists( local.result, "error" ) ? local.result.error : "TextAnvil failed";
			local.code = structKeyExists( local.result, "errorCode" ) ? local.result.errorCode : 0;
			throw( type="TextAnvil.Error", message=local.message, detail="errorCode " & local.code );
		}
		return local.result.text;
	}

	/** Run a transform (or comma-separated chain) and return the decoded JSON envelope. */
	public struct function run( required string text, required string type ) {
		// type is spliced into the command line, so it must be a plain id list
		if ( !reFind( "^[a-zA-Z0-9_,]+$", arguments.type ) ) {
			throw( type="TextAnvil.Error", message="Invalid transform type", detail=arguments.type );
		}
		if ( find( '"', variables.iniPath ) ) {
			throw( type="TextAnvil.Error", message="iniPath may not contain a double quote", detail=variables.iniPath );
		}
		local.tempFile = getTempDirectory() & "textanvil-" & createUUID() & ".txt";
		fileWrite( local.tempFile, arguments.text, "utf-8" );
		try {
			local.args = '--type "' & arguments.type & '" --in "' & local.tempFile & '" --json';
			if ( len( variables.iniPath ) ) {
				local.args &= ' --ini "' & variables.iniPath & '"';
			}
			local.raw = this.runCli( local.args );
		} finally {
			deleteQuietly( local.tempFile );
		}
		if ( !isJSON( local.raw ) ) {
			throw( type="TextAnvil.Error", message="TextAnvil returned no JSON envelope", detail=local.raw );
		}
		return deserializeJSON( local.raw );
	}

	/** Array of structs with id, label, and group for every transform. */
	public array function listTypes() {
		local.raw = this.runCli( "--list --json" );
		if ( !isJSON( local.raw ) ) {
			throw( type="TextAnvil.Error", message="TextAnvil returned no JSON envelope", detail=local.raw );
		}
		return deserializeJSON( local.raw ).types;
	}

	/**
	 * Run the exe with an argument string and return trimmed stdout.
	 * Called as this.runCli() on purpose: on ACF2016 an unscoped internal
	 * call to a method that wraps cfexecute mis-scopes the captured output.
	 */
	public string function runCli( required string args ) {
		var execOut = "";
		var execErr = "";
		cfexecute( name=variables.exePath, arguments=arguments.args, variable="execOut", errorVariable="execErr", timeout=variables.timeout );
		return trim( execOut );
	}

	private void function deleteQuietly( required string path ) {
		try {
			if ( fileExists( arguments.path ) ) {
				fileDelete( arguments.path );
			}
		} catch ( any ignored ) {
		}
	}

}
