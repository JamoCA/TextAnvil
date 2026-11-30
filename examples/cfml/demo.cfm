<!--- TextAnvil cfexecute demo. Point exePath at textanvil-cli.exe. --->
<cfscript>
	// The exe path is fixed on purpose: never let a request parameter choose
	// which program a page runs. Adjust this line for your own layout.
	exePath = getDirectoryFromPath( getCurrentTemplatePath() ) & "..\..\dist\textanvil-cli.exe";
	anvil = new TextAnvilClient( exePath=exePath );
	samples = [
		[ "text": "THE BEST OF ME (LIVE)", "type": "title" ],
		[ "text": "<p>Hi &amp; bye</p>", "type": "striphtml,keystring" ],
		[ "text": "see https://example.com/Path and mail jane@example.org", "type": "upper" ]
	];
	results = [];
	for ( sample in samples ) {
		arrayAppend( results, [
			"type":   sample.type,
			"input":  sample.text,
			"output": anvil.transform( sample.text, sample.type )
		] );
	}
</cfscript>
<cfoutput>
<h1>TextAnvil via cfexecute</h1>
<table border="1" cellpadding="6">
	<tr><th>type</th><th>input</th><th>output</th></tr>
	<cfloop array="#results#" index="row">
		<tr>
			<td>#encodeForHTML( row.type )#</td>
			<td>#encodeForHTML( row.input )#</td>
			<td>#encodeForHTML( row.output )#</td>
		</tr>
	</cfloop>
</table>
<h2>Available transforms</h2>
<ul>
	<cfloop array="#anvil.listTypes()#" index="t">
		<li><code>#encodeForHTML( t.id )#</code> - #encodeForHTML( t.label )# (#encodeForHTML( t.group )#)</li>
	</cfloop>
</ul>
</cfoutput>
