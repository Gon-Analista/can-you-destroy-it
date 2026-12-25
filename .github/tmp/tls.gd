extends SceneTree
func _initialize() -> void:
	var sys := OS.get_system_ca_certificates()
	print("raices del sistema: ", sys.count("BEGIN CERTIFICATE"))
	var c := X509Certificate.new()
	c.load(OS.get_cmdline_user_args()[0])
	for o: Array in [["sistema", null], ["propio", TLSOptions.client(c)]]:
		var h := HTTPRequest.new()
		root.add_child(h)
		await process_frame
		if o[1]: h.set_tls_options(o[1])
		h.request("https://can-you-destroy-it.pages.dev/manifest.json")
		var a: Array = await h.request_completed
		print("TLS con ", o[0], ": resultado ", a[0], " http ", a[1], " bytes ", a[3].size())
	quit()
