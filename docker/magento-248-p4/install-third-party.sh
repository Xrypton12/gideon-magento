#!/usr/bin/env bash
# Add Composer repositories and third-party packages (2.4.6 shop → 2.4.8-p4).
# Requires ~/.composer/auth.json with keys for repo.magento.com and any commercial feeds (Amasty, Swissup, Magmodules, Magecomp).
set -euo pipefail
cd /var/www/html

export COMPOSER_HOME=/var/www/.composer
export COMPOSER_ALLOW_SUPERUSER="${COMPOSER_ALLOW_SUPERUSER:-1}"
export COMPOSER_MEMORY_LIMIT=-1

echo ">> Registering additional Composer repositories..."
composer config repositories.magecomp composer https://package.magecomp.com/
composer config repositories.swissuplabs composer https://ci.swissuplabs.com/api/packages.json
composer config repositories.hs-module-image-clean vcs https://github.com/hungersoft/magento2-image-clean.git
composer config repositories.hs-module-all vcs https://github.com/hungersoft/module-all.git
composer config repositories.amasty composer https://composer.amasty.com/community/
composer config repositories.magmodules composer https://packages.magmodules.eu/

echo ">> composer require (third-party extensions; resolves to latest compatible within ^ constraints)..."
composer require --no-interaction --no-progress --with-all-dependencies \
  'amasty/ogrid:^1.5' \
  'amasty/module-mage-248-fix:^1.0' \
  'amasty/sorting:^2.15' \
  'aws/aws-sdk-php:^3.0' \
  'community-engineering/language-nl_nl:^0.0.65' \
  'interactivated/customerreview:^2.1' \
  'magecomp/magento-2-image-clean:^1.0' \
  'magmodules/m2-googleshopping:^2.3' \
  'multisafepay/magento2:^3.10' \
  'swissup/argento-m2:^1.48' \
  'swissup/firecheckout:^1.33' \
  'swissup/module-abandoned-cart:^1.1' \
  'swissup/module-ajaxlayerednavigation:^1.5' \
  'swissup/module-email-templates:^1.2' \
  'swissup/module-maintenance:^2.1' \
  'swissup/module-marketplace:^1.10' \
  'swissup/module-pdf-invoice:^1.4' \
  'temando/module-shipping-remover:^1.0'

echo ">> Third-party Composer step done."
