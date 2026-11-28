// CreatorOS afterPack hook.
//
// electron-builder packs the NSIS installer from this app directory. ASAR integrity is added
// before this hook runs; this hook flips Electron fuses, then signs CreatorOS.exe. Signing before
// NSIS compresses the app is required: a post-build signature cannot reach bytes already embedded
// in the installer.
//
// With no certificate the fuse step still runs and signing is skipped: unsigned development
// builds work, but a certified build fails if CreatorOS.exe cannot be signed.
const path = require('node:path');

module.exports = async function afterPack(context) {
  const options = context.packager.platformSpecificBuildOptions || {};
  const signtoolOptions = options.signtoolOptions || {};
  const hasCertificate = Boolean(
    signtoolOptions.certificateSha1 ||
      signtoolOptions.certificateFile ||
      process.env.CSC_LINK ||
      process.env.WIN_CSC_LINK
  );

  // These fuses are security properties, not build cosmetics: they disable Electron's Node CLI
  // escape hatches and require the app to be loaded from the integrity-protected asar. Apply them
  // before signing so the Authenticode digest covers the flipped executable.
  // addElectronFuses expects the numeric FuseV1Options wire keys (generateFuseConfig maps the
  // friendly YAML names before calling it). Named keys here would be silently ignored.
  await context.packager.addElectronFuses(context, {
    version: '1',
    0: false, // RunAsNode
    1: true, // EnableCookieEncryption
    2: false, // EnableNodeOptionsEnvironmentVariable
    3: false, // EnableNodeCliInspectArguments
    4: true, // EnableEmbeddedAsarIntegrityValidation
    5: true, // OnlyLoadAppFromAsar
  });

  if (!hasCertificate) {
    return;
  }

  const appExe = path.join(context.appOutDir, 'CreatorOS.exe');
  const signed = await context.packager.signIf(appExe);
  if (!signed) {
    throw new Error(
      `CreatorOS.exe was not signed before NSIS packaging: ${appExe}. ` +
        'Refusing to build an installer whose embedded application is unsigned.'
    );
  }
};
