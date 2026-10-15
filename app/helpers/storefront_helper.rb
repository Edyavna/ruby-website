require "digest"

module StorefrontHelper
  def banner_crop_style(slide)
    "--crop-x: #{slide.crop_x.to_f}%; --crop-y: #{slide.crop_y.to_f}%; --crop-zoom: #{slide.zoom.to_f};"
  end

  def product_card_metadata(product)
    sizes = product.sizes.present? ? product.sizes.join(" / ") : "Размер не указан"
    [sizes, product.brand_name.presence].compact.join(" · ")
  end

  def storefront_asset_path(filename)
    digest = Digest::SHA256.file(Rails.root.join("public", filename)).hexdigest.first(12)
    "/#{filename}?v=#{digest}"
  end

  def store_name
    ENV.fetch("STORE_NAME", "LINE objects")
  end

  def store_wordmark
    return store_name unless store_name == "LINE objects"

    safe_join([tag.span("LINE", class: "brand-display-word"), " objects"])
  end

  def store_telegram_url(product = nil)
    username = ENV["STORE_TELEGRAM_USERNAME"].to_s.strip.delete_prefix("@")
    return unless username.match?(/\A[a-zA-Z0-9_]{5,32}\z/)

    url = "https://t.me/#{username}"
    return url unless product

    message = "Здравствуйте! Интересует #{product.name}. #{product_url(product)}"
    "#{url}?#{ { text: message }.to_query }"
  end

  def catalog_parameters
    params.permit(:category_id, :size, :min_price, :max_price, :sort, sizes: [], colors: []).to_h.except("q").merge(
      "q" => Product.normalize_search_query(params[:q]).presence
    ).compact
  end

  def catalog_return_path
    query = params[:catalog].respond_to?(:permit) ? params[:catalog].permit(:category_id, :size, :min_price, :max_price, :sort, :q, sizes: [], colors: []).to_h : {}
    root_path(query)
  end

  def admin_products_return_path
    admin_products_path(q: Product.normalize_search_query(params[:q]).presence)
  end

  def product_count_label(count)
    ending = if (count % 100).between?(11, 14)
      "товаров"
    elsif count % 10 == 1
      "товар"
    elsif (count % 10).between?(2, 4)
      "товара"
    else
      "товаров"
    end
    "#{count} #{ending}"
  end
end
