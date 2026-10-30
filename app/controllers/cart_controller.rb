class CartController < ApplicationController
  def index
  end

  def items
    ids = Array(params[:ids]).first(100).grep(String).select { |id| id.match?(/\A\d+\z/) }
    products = current_store.products.visible.where(id: ids).includes(:product_variants).with_attached_images.with_attached_image
    response.headers["Cache-Control"] = "no-store"
    render json: products.map { |product|
      image = product.gallery_attachments.first
      {
        id: product.id.to_s,
        name: product.name,
        price: product.price.to_s("F"),
        quantity: product.quantity,
        sizes: product.sizes,
        size_stock: product.size_stock,
        color: product.color,
        brand: product.brand_name,
        url: product_path(product),
        image: image ? rails_storage_proxy_path(image, only_path: true) : nil
      }
    }
  end

  def checkout
    rows = params[:items]
    return invalid_cart("Добавьте товары в корзину.") unless rows.is_a?(Array) && rows.size.between?(1, 100)
    return invalid_cart unless rows.all? { |row| row.respond_to?(:permit) && row[:id].to_s.match?(/\A\d+\z/) }

    products = current_store.products.visible.where(id: rows.map { |row| row[:id] }).includes(:product_variants).index_by { |product| product.id.to_s }
    total = 0.to_d
    lines = []
    requested = Hash.new(0)
    rows.each_with_index do |row, index|
      product = products[row[:id].to_s]
      size = row[:size].to_s
      quantity = row[:quantity].to_s
      return invalid_cart unless product && quantity.match?(/\A[1-9]\d?\z/)
      return invalid_cart unless product.sizes.empty? ? size.empty? : product.sizes.include?(size)
      key = product.size_stock ? [product.id, size] : product.id
      requested[key] += quantity.to_i
      available = product.stock_for(size)
      if requested[key] > available
        label = size.present? ? " (размер #{size})" : ""
        return invalid_cart("Недостаточно товара «#{product.name}»#{label}: в наличии #{available} шт. Уменьшите количество в корзине.")
      end

      subtotal = product.price * quantity.to_i
      total += subtotal
      details = [size.presence && "Размер: #{size}", product.color.presence].compact.join(", ")
      lines << "#{index + 1}. #{product.name}\n#{details}\n#{quantity} шт. × #{money(product.price)} = #{money(subtotal)}\n#{product_url(product)}"
    end
    contact = helpers.store_telegram_url
    return invalid_cart("Контакт магазина пока недоступен.") unless contact

    message = "Здравствуйте! Хочу заказать в #{helpers.store_name}:\n\n#{lines.join("\n\n")}\n\nИтого: #{money(total)}\nПодскажите, пожалуйста, наличие и условия доставки."
    return invalid_cart("Заказ слишком большой для одного сообщения. Разделите его на несколько заказов.") if message.length > 3500

    # Telegram treats a literal '+' as text rather than a space in the draft.
    query = { text: message }.to_query.gsub("+", "%20")
    render json: { url: "#{contact}?#{query}" }
  end

  private

  def invalid_cart(message = "Состав корзины изменился. Проверьте наличие товаров и выбранные размеры.")
    render json: { error: message }, status: :unprocessable_entity
  end

  def money(amount)
    helpers.number_to_currency(amount, unit: "₽", format: "%n %u", precision: 2,
      delimiter: " ", separator: ",", strip_insignificant_zeros: true)
  end
end
