from Crypto.PublicKey import ECC

key = ECC.generate(curve='P-256')
private_key = key.export_key(format='PEM')
public_key = key.public_key().export_key(format='PEM')

with open("ecc_private.pem", "wt") as f:
    f.write(private_key)

with open("ecc_public.pem", "wt") as f:
    f.write(public_key)

print("Private Key and Public Key have been generated and saved to files.")
print("Public Key = ", public_key)
print("Private Key = ", private_key)